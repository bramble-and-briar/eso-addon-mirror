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

local addonName = "LFGrimFocus"

-- The spectral arrow can replace the slotted ability while it is ready.
local grimFocus = { abilityId = 61902, arrowId = 61907, stackId = 122585, threshold = 5 }
local mercilessResolve = { abilityId = 61919, arrowId = 61930, stackId = 122586, threshold = 5 }
local relentlessFocus = { abilityId = 61927, arrowId = 61932, stackId = 122587, threshold = 4 }
local variants = { grimFocus, mercilessResolve, relentlessFocus }
local variantsBySlotId = {}

local bars = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local oakensoulRingId = 187658
local firstSlot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
local lastSlot = ACTION_BAR_ULTIMATE_SLOT_INDEX
local emptyTexture = "LFGrimFocus/circle-empty.dds"
local filledTexture = "LFGrimFocus/circle-filled.dds"
local highlightStyles = {
    redWhite = { circle = filledTexture, glow = "LFGrimFocus/circle-glow.dds" },
    redBlue = { circle = "LFGrimFocus/circle-ready.dds", glow = "LFGrimFocus/circle-ready-glow.dds" },
    blueBlue = { circle = "LFGrimFocus/circle-ready-blue.dds", glow = "LFGrimFocus/circle-pale-glow.dds" },
}
local defaultArcRadius = 37
local arcMidpoint = math.rad(135)
local circleAngleStep = math.rad(18)
local chordPerRadius = 2 * math.sin(circleAngleStep / 2)
local glowScale = 1.55
local steadyGlowAlpha = 0.60
local pulseScale = 1.86
local peakPulseAlpha = 0.86
local pulseRiseMs = 75
local pulseFallMs = 325
local minCircleSize, maxCircleSize = 4, 16

local defaults = {
    showOutOfCombat = true,
    hideAtZeroStacks = false,
    circleSize = 8,
    highlightWhenReady = true,
    highlightStyle = "redBlue",
}
local settings
local globalSettings
local character
local circles
local indicator
local glowLayer
local glows
local pulseLayer
local pulseGlows
local glowPulse
local glowActive = false
local previewCircles
local previewGlows
local previewReticle
local slottedVariant
local stacks = 0
local inCombat = false

local function validateProfile(profile)
    for key, default in pairs(defaults) do
        if type(profile[key]) ~= type(default) then profile[key] = default end
    end
    local size = profile.circleSize
    if size < minCircleSize or size > maxCircleSize or size % 1 ~= 0 then
        profile.circleSize = defaults.circleSize
    end
    if not highlightStyles[profile.highlightStyle] then profile.highlightStyle = defaults.highlightStyle end
end

local function selectSettings()
    if character.useCharacterSettings then
        if not character.settings then
            local profile = {}
            for key in pairs(defaults) do profile[key] = globalSettings[key] end
            character.settings = profile
        end
        settings = character.settings
    else
        settings = globalSettings
    end
end

local function indexAbilities()
    for _, variant in ipairs(variants) do
        variantsBySlotId[variant.abilityId] = variant
        variantsBySlotId[variant.arrowId] = variant
    end
end

local function findVariantOnBar(bar)
    for slot = firstSlot, lastSlot do
        if GetSlotType(slot, bar) == ACTION_TYPE_ABILITY then
            local variant = variantsBySlotId[GetSlotBoundId(slot, bar)]
            if variant then return variant end
        end
    end
end

local function findSlottedVariant()
    local activeBar = GetActiveHotbarCategory()
    if activeBar == HOTBAR_CATEGORY_WEREWOLF
        or GetItemId(BAG_WORN, EQUIP_SLOT_RING1) == oakensoulRingId
        or GetItemId(BAG_WORN, EQUIP_SLOT_RING2) == oakensoulRingId then
        return findVariantOnBar(activeBar)
    end
    return findVariantOnBar(HOTBAR_CATEGORY_PRIMARY) or findVariantOnBar(HOTBAR_CATEGORY_BACKUP)
end

local function updateVisibility()
    local hideOutOfCombat = not inCombat and (not settings.showOutOfCombat or (stacks == 0 and settings.hideAtZeroStacks))
    indicator:SetHidden(not slottedVariant or hideOutOfCombat)
end

local function setCircleTextures(group, filled, texture)
    for index, circle in ipairs(group) do
        circle:SetTexture(index <= filled and texture or emptyTexture)
    end
end

local function updateFills()
    local texture = glowActive and highlightStyles[settings.highlightStyle].circle or filledTexture
    setCircleTextures(circles, stacks, texture)
end

local function setGlowTextures(group, texture)
    for _, glow in ipairs(group) do glow:SetTexture(texture) end
end

local function updateHighlightTextures()
    local texture = highlightStyles[settings.highlightStyle].glow
    setGlowTextures(glows, texture)
    setGlowTextures(pulseGlows, texture)
    updateFills()
end

local function updateGlow(animate)
    local ready = settings.highlightWhenReady and slottedVariant ~= nil and stacks >= slottedVariant.threshold
    if ready == glowActive then return end

    glowActive = ready
    glowLayer:SetHidden(not ready)
    if not ready then
        glowPulse:Stop()
        pulseLayer:SetAlpha(0)
    elseif animate and not indicator:IsControlHidden() then
        glowPulse:PlayFromStart()
    end
end

local function layoutCircles(group, anchor, count)
    local size = settings.circleSize
    -- Keep the angular spacing fixed. Expand the radius enough to preserve
    -- the default edge-to-edge gap, and keep small circles clear of the reticle.
    local radius = defaultArcRadius + math.max(0, size - defaults.circleSize) / chordPerRadius
    for index, circle in ipairs(group) do
        circle:SetHidden(index > count)
        if index <= count then
            -- Fill from near the left reticle mark towards the top mark.
            local angle = arcMidpoint + ((count + 1) / 2 - index) * circleAngleStep
            local x = radius * math.cos(angle)
            local y = -radius * math.sin(angle)
            circle:SetDimensions(size, size)
            circle:ClearAnchors()
            circle:SetAnchor(CENTER, anchor, CENTER, x, y)
        end
    end
end

local function layoutGlows(group, count, scale)
    local size = settings.circleSize * scale
    for index, glow in ipairs(group) do
        glow:SetHidden(index > count)
        glow:SetDimensions(size, size)
    end
end

local function updatePreview()
    if not previewCircles then return end

    local count = slottedVariant and slottedVariant.threshold or grimFocus.threshold
    local highlighted = settings.highlightWhenReady
    local style = highlightStyles[settings.highlightStyle]
    layoutCircles(previewCircles, previewReticle, count)
    layoutGlows(previewGlows, highlighted and count or 0, glowScale)
    setCircleTextures(previewCircles, highlighted and count or 2, highlighted and style.circle or filledTexture)
    setGlowTextures(previewGlows, style.glow)
end

local function layoutIndicators()
    if slottedVariant then
        local count = slottedVariant.threshold
        layoutCircles(circles, indicator, count)
        layoutGlows(glows, count, glowScale)
        layoutGlows(pulseGlows, count, pulseScale)
    end
    updatePreview()
end

local function readStacks()
    if not slottedVariant then return 0 end

    for index = 1, GetNumBuffs("player") do
        local _, _, _, _, count, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
        if abilityId == slottedVariant.stackId then return count end
    end
    return 0
end

local function updateStacks(count, animate)
    stacks = count
    updateVisibility()
    updateGlow(animate)
    updateFills()
end

local function refreshStacks()
    updateStacks(readStacks(), false)
end

local function refreshBars()
    local variant = findSlottedVariant()
    if variant == slottedVariant then return false end

    slottedVariant = variant
    layoutIndicators()
    refreshStacks()
    return true
end

local function onWornSlotUpdated(_, _, slot)
    if slot == EQUIP_SLOT_RING1 or slot == EQUIP_SLOT_RING2 then
        refreshBars()
    end
end

local function onEffectChanged(_, changeType, effectSlot, effectName, unitTag, beginTime, endTime, count,
    iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId)
    if unitTag ~= "player" or not slottedVariant or abilityId ~= slottedVariant.stackId then return end

    if changeType == EFFECT_RESULT_FADED then
        -- Spending can replace the stack effect with one for the remaining stacks.
        refreshStacks()
        return
    end
    updateStacks(count, true)
end

local function onCombatChanged(_, isInCombat)
    inCombat = isInCombat
    updateVisibility()
end

local function onPlayerActivated()
    inCombat = IsUnitInCombat("player")
    if not refreshBars() then
        refreshStacks()
    end
end

local function createCircles(parent)
    local group = {}
    for index = 1, grimFocus.threshold do
        group[index] = WINDOW_MANAGER:CreateControl("$(parent)Circle" .. index, parent, CT_TEXTURE)
    end
    return group
end

local function createGlows(parent, anchors, alpha)
    local group = {}
    local texture = highlightStyles[settings.highlightStyle].glow
    for index, anchor in ipairs(anchors) do
        local glow = WINDOW_MANAGER:CreateControl("$(parent)Halo" .. index, parent, CT_TEXTURE)
        glow:SetAnchor(CENTER, anchor, CENTER)
        glow:SetTexture(texture)
        glow:SetDrawLayer(DL_BACKGROUND)
        glow:SetInheritAlpha(true)
        glow:SetAlpha(alpha)
        group[index] = glow
    end
    return group
end

local function createGlow()
    glowLayer = WINDOW_MANAGER:CreateControl("LFGrimFocusGlow", indicator, CT_CONTROL)
    glowLayer:SetAnchorFill(indicator)
    glowLayer:SetHidden(true)
    glows = createGlows(glowLayer, circles, steadyGlowAlpha)

    -- The wider pulse fades over the steady halo, which keeps its own brightness.
    pulseLayer = WINDOW_MANAGER:CreateControl("LFGrimFocusPulse", glowLayer, CT_CONTROL)
    pulseLayer:SetAnchorFill(glowLayer)
    pulseLayer:SetAlpha(0)
    pulseGlows = createGlows(pulseLayer, circles, 1)

    glowPulse = ANIMATION_MANAGER:CreateTimeline()
    glowPulse:SetPlaybackType(ANIMATION_PLAYBACK_ONE_SHOT, 1)
    local rise = glowPulse:InsertAnimation(ANIMATION_ALPHA, pulseLayer, 0)
    rise:SetAlphaValues(0, peakPulseAlpha)
    rise:SetDuration(pulseRiseMs)
    local fall = glowPulse:InsertAnimation(ANIMATION_ALPHA, pulseLayer, pulseRiseMs)
    fall:SetAlphaValues(peakPulseAlpha, 0)
    fall:SetDuration(pulseFallMs)
end

local function createIndicator()
    indicator = WINDOW_MANAGER:CreateControl("LFGrimFocusIndicator", ZO_ReticleContainer, CT_CONTROL)
    indicator:SetAnchor(CENTER, ZO_ReticleContainerReticle, CENTER)
    indicator:SetDimensions(1, 1)
    indicator:SetHidden(true)
    circles = createCircles(indicator)
    createGlow()
end

local function createPreview(parent)
    previewReticle = WINDOW_MANAGER:CreateControl("LFGrimFocusPreviewReticle", parent, CT_TEXTURE)
    previewReticle:SetAnchor(CENTER, parent, CENTER, 20, 25)
    previewReticle:SetDimensions(64, 64)
    previewReticle:SetTexture("EsoUI/Art/Reticle/reticleAnim.dds")
    previewReticle:SetTextureCoords(15 / 16, 1, 0, 1)
    previewCircles = createCircles(previewReticle)
    previewGlows = createGlows(previewReticle, previewCircles, steadyGlowAlpha)
    updatePreview()
end

local function registerSettings()
    local menu = LibAddonMenu2
    if not menu then return end

    local panelName = addonName .. "Settings"
    menu:RegisterAddonPanel(panelName, {
        type = "panel",
        name = addonName,
        registerForDefaults = true,
        registerForRefresh = true,
    })
    menu:RegisterOptionControls(panelName, {
        {
            type = "dropdown",
            name = "Settings scope",
            tooltip = "Use shared global settings or settings for this character. Your first switch to Per-character copies the current global settings.",
            choices = { "Global", "Per-character" },
            choicesValues = { "global", "character" },
            -- Reset to Defaults applies to the profile currently being edited.
            getFunc = function() return character.useCharacterSettings and "character" or "global" end,
            setFunc = function(value)
                character.useCharacterSettings = value == "character"
                selectSettings()
                updateVisibility()
                updateGlow(false)
                updateHighlightTextures()
                layoutIndicators()
            end,
        },
        {
            type = "checkbox",
            name = "Show out of combat",
            default = defaults.showOutOfCombat,
            getFunc = function() return settings.showOutOfCombat end,
            setFunc = function(value)
                settings.showOutOfCombat = value
                updateVisibility()
            end,
        },
        {
            type = "checkbox",
            name = "Hide at zero stacks",
            tooltip = "Hide the indicator at zero stacks while out of combat.",
            default = defaults.hideAtZeroStacks,
            getFunc = function() return settings.hideAtZeroStacks end,
            setFunc = function(value)
                settings.hideAtZeroStacks = value
                updateVisibility()
            end,
        },
        {
            type = "checkbox",
            name = "Highlight when ready",
            tooltip = "Pulse once when the spectral arrow becomes ready, then keep the glow while you can fire it.",
            default = defaults.highlightWhenReady,
            getFunc = function() return settings.highlightWhenReady end,
            setFunc = function(value)
                settings.highlightWhenReady = value
                updateGlow(false)
                updateFills()
                updatePreview()
            end,
        },
        {
            type = "dropdown",
            name = "Highlight style",
            choices = { "Red with white glow", "Red with blue glow", "Blue with glow" },
            choicesValues = { "redWhite", "redBlue", "blueBlue" },
            default = defaults.highlightStyle,
            disabled = function() return not settings.highlightWhenReady end,
            getFunc = function() return settings.highlightStyle end,
            setFunc = function(value)
                settings.highlightStyle = value
                updateHighlightTextures()
                updatePreview()
            end,
        },
        {
            type = "slider",
            name = "Circle size",
            min = minCircleSize,
            max = maxCircleSize,
            step = 1,
            decimals = 0,
            default = defaults.circleSize,
            getFunc = function() return settings.circleSize end,
            setFunc = function(value)
                settings.circleSize = value
                layoutIndicators()
            end,
        },
        { type = "custom", minHeight = 128, maxHeight = 128, createFunc = createPreview },
    })
end

local function onAddonLoaded(_, name)
    if name ~= addonName then return end
    EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)

    globalSettings = ZO_SavedVars:NewAccountWide("LFGrimFocusSavedVariables", 1, nil, defaults)
    character = ZO_SavedVars:NewCharacterIdSettings("LFGrimFocusSavedVariables", 1, "Character", { useCharacterSettings = false })
    validateProfile(globalSettings)
    if type(character.useCharacterSettings) ~= "boolean" then character.useCharacterSettings = false end
    if character.settings ~= nil then
        if type(character.settings) ~= "table" then character.settings = {} end
        validateProfile(character.settings)
    end
    selectSettings()
    indexAbilities()
    createIndicator()
    registerSettings()
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_ACTIVATED, onPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_COMBAT_STATE, onCombatChanged)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ACTION_SLOT_UPDATED, refreshBars)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, refreshBars)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, refreshBars)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, onWornSlotUpdated)
    EVENT_MANAGER:AddFilterForEvent(addonName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_EFFECTS_FULL_UPDATE, refreshStacks)
    for _, variant in ipairs(variants) do
        local namespace = addonName .. variant.stackId
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_EFFECT_CHANGED, onEffectChanged)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, variant.stackId)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    end
end

EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ADD_ON_LOADED, onAddonLoaded)
