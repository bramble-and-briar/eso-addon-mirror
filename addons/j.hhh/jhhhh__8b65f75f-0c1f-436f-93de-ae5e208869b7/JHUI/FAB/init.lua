--- @class (partial) FancyActionBar
--- @field __index FancyActionBar
--- @field constants FancyActionBarConstants
FancyActionBar = {}
FancyActionBar.__index = FancyActionBar

--- @class (partial) FancyActionBar
local FancyActionBar = FancyActionBar

FancyActionBar.variableVersion = 1

FancyActionBar.defaultCharacter =
{
    -- for character specific ability tracking
    useAccountWide = true,

    configChanges = {},
    configProfiles = {},
    selectedConfigProfile = 1,
    nextConfigProfileId = 1,
    dynamicAbilityConfig = false,


    hideOnNoTargetGlobal = false,
    hideOnNoTargetList = {},

    noTargetFade = false,
    noTargetAlpha = 90,
    debuffConfigUpgraded = false,
}
FancyActionBar.defaultSettings =
{
    variablesValidated = false,
    -- ability tracking

    configChanges = {},
    configProfiles = {},
    selectedConfigProfile = 1,
    nextConfigProfileId = 1,
    dynamicAbilityConfig = false,
    forceGamepadStyle = false,
    keyboardBounceAnimation = false,

    externalBuffs = false,
    externalBlackListRun = false,
    externalBlackList = {},

    multiTargetBlackListRun = false,
    multiTargetBlacklist = {},

    advancedDebuff = false,
    keepLastTarget = true,
    debuffConfigUpgraded = false,

    hideOnNoTargetGlobal = false,
    hideOnNoTargetList = {},

    noTargetFade = false,
    noTargetAlpha = 90,
    applyActionBarSkillStyles = false,

    durationMin = 2,
    durationMax = 120,
    showCastDuration = true,
    showToggleTicks = false,

    showStackCount = true,
    showOvertauntStacks = false,
    showTargetCount = true,
    showSingleTargetInstance = false,
    ignoreTrapPlacement = false,
    useSplitShalksTimers = true,
    showSoonestExpire = false,
    ignoreUngroupedAliies = false,

    -- general
    lockInTrade = true,
    staticBars = true,
    frontBarTop = true,
    activeBarTop = false,
    hideLockedBar = true,
    repositionActiveBar = true,
    showHotkeys = true,
    showHotkeysUltGP = true,
    hideCompanionUlt = false,
    showHighlight = false,
    highlightColor = { 0, 1, 0, 0.7 },
    highlightExpire = false,
    highlightExpireColor = { 1, 0, 0, 0.7 },
    toggledHighlight = false,
    toggledColor = { 1, 1, 1, 0.7 },
    abilitySlotOffsetXKB = 2,
    barXOffsetKB = 0,
    barYOffsetKB = 0,
    abilitySlotOffsetXGP = 19,
    barXOffsetGP = 0,
    barYOffsetGP = 7,
    moveHealthBar = true,
    moveResourceBars = ZO_IsConsoleOrGameCoreUI(),
    moveBuffs = ZO_IsConsoleOrGameCoreUI(),
    moveSynergy = ZO_IsConsoleOrGameCoreUI(),
    forceReposition = false,
    forceAzurahMover = false,

    -- inactive bar visibility
    alphaInactive = 50,
    desaturationInactive = 55,
    tintInactive = { 1, 1, 1, 1 },
    overlayFrameAlphaInactive = 100,
    overlayBgAlphaInactive = 65,
    -- active bar visibility
    applyActiveBarAlpha = true,
    applyActiveBarDesaturation = true,
    applyActiveBarTint = true,
    alphaUsable = 100,
    alphaUnusable = 85,
    desatUsable = 0,
    desatUnusable = 0,
    tintUsable = { 1, 1, 1, 1 },
    tintUnusable = { 0.76, 0.76, 0.76, 1 },
    overlayFrameAlphaActive = 90,
    overlayBgAlphaActive = 80,
    -- timer display settings
    delayFade = true,
    fadeDelay = 2,
    showDecimal = "Expire",
    showDecimalStart = 2,
    showExpire = true,
    showExpireStart = 2,
    expireColor = { 1, 0, 0 },
    showTickExpire = false,
    showTickStart = 2,
    tickColor = { 1, 1, 0 },
    allowParentTime = false,
    parentTimeBlackListRun = false,
    parentTimeBlacklist = {},
    -- keyboard UI visuals
    -- duration
    fontNameKB = "Univers 67",
    fontSizeKB = 24,
    fontTypeKB = "thick-outline",
    timeYKB = 0,
    timeFrontOffsetKB = 0,
    timeBackOffsetKB = 0,
    timeColorKB = { 1, 1, 1 },
    -- stacks
    fontNameStackKB = "Univers 67",
    fontSizeStackKB = 20,
    fontTypeStackKB = "thick-outline",
    stackXKB = 37,
    stackYKB = 1,
    stackColorKB = { 1, 1, 1 },
    -- targets
    fontNameTargetKB = "Univers 67",
    fontSizeTargetKB = 20,
    fontTypeTargetKB = "thick-outline",
    targetXKB = 3,
    targetYKB = 1,
    targetColorKB = { 1, 1, 1 },
    -- ult duration
    ultShowKB = true,
    ultNameKB = "Univers 67",
    ultSizeKB = 24,
    ultTypeKB = "thick-outline",
    ultXKB = 37,
    ultYKB = 7,
    ultColorKB = { 1, 1, 1 },
    -- ult value
    ultValueEnableKB = true,
    ultValueModeKB = 1,
    ultValueNameKB = "Univers 67",
    ultValueSizeKB = 20,
    ultValueTypeKB = "outline",
    ultValueXKB = -2,
    ultValueYKB = -5,
    ultValueColorKB = { 1, 1, 1 },
    ultValueThresholdKB = 0.9,
    ultUsableThresholdColorKB = { 1, 1, 1 },
    ultUsableValueColorKB = { 1, 1, 1 },
    ultMaxValueColorKB = { 1, 1, 1 },
    -- companion
    ultValueEnableCompanionKB = true,
    ultValueModeCompanionKB = 1,
    ultValueCompanionXKB = 0,
    ultValueCompanionYKB = 0,
    -- quick slot
    qsTimerEnableKB = true,
    qsNameKB = "Univers 67",
    qsSizeKB = 24,
    qsTypeKB = "outline",
    qsXKB = 0,
    qsYKB = 10,
    qsColorKB = { 1, 1, 1 },
    qsStackNameKB = "Univers 67",
    qsStackSizeKB = 18,
    qsStackTypeKB = "soft-shadow-thin",
    qsStackColorKB = { 1, 1, 1 },
    quickSlotCustomXOffsetKB = 0,
    quickSlotCustomYOffsetKB = 0,
    -- gamepad UI visuals
    useThinFrames = false,
    -- duration
    fontNameGP = "Univers 67",
    fontSizeGP = 35,
    fontTypeGP = "thick-outline",
    timeYGP = -2,
    timeFrontOffsetGP = 0,
    timeBackOffsetGP = 0,
    timeColorGP = { 1, 1, 1 },
    -- stacks
    fontNameStackGP = "Univers 67",
    fontSizeStackGP = 23,
    fontTypeStackGP = "thick-outline",
    stackXGP = 37,
    stackYGP = 1,
    stackColorGP = { 1, 1, 1 },
    -- targets
    fontNameTargetGP = "Univers 67",
    fontSizeTargetGP = 23,
    fontTypeTargetGP = "thick-outline",
    targetXGP = 3,
    targetYGP = 1,
    targetColorGP = { 1, 1, 1 },
    -- ult
    ultShowGP = true,
    ultNameGP = "Univers 67",
    ultSizeGP = 35,
    ultTypeGP = "thick-outline",
    ultXGP = 0,
    ultYGP = 10,
    ultColorGP = { 1, 1, 1 },
    ultimateSlotCustomXOffsetKB = 0,
    ultimateSlotCustomYOffsetKB = 0,
    ultimateSlotCustomXOffsetGP = 0,
    ultimateSlotCustomYOffsetGP = 0,
    -- ult value
    ultValueEnableGP = true,
    ultValueModeGP = 1,
    ultValueNameGP = "Univers 67",
    ultValueSizeGP = 24,
    ultValueTypeGP = "outline",
    ultValueXGP = -4,
    ultValueYGP = 0,
    ultValueColorGP = { 1, 1, 1 },
    ultValueThresholdGP = 0.9,
    ultUsableThresholdColorGP = { 1, 1, 1 },
    ultUsableValueColorGP = { 1, 1, 1 },
    ultMaxValueColorGP = { 1, 1, 1 },
    ultFillFrameAlpha = 0,
    ultFillBarAlpha = 0,
    -- companion
    ultValueEnableCompanionGP = true,
    ultValueModeCompanionGP = 1,
    ultValueCompanionXGP = -4,
    ultValueCompanionYGP = 0,
    -- quick slot
    qsTimerEnableGP = true,
    qsNameGP = "Univers 67",
    qsSizeGP = 35,
    qsTypeGP = "outline",
    qsXGP = 0,
    qsYGP = 12,
    qsColorGP = { 1, 1, 1 },
    qsStackNameGP = "Univers 67",
    qsStackSizeGP = 22,
    qsStackTypeGP = "soft-shadow-thin",
    qsStackColorGP = { 1, 1, 1 },
    quickSlotCustomXOffsetGP = 0,
    quickSlotCustomYOffsetGP = 0,
    -- both
    ultFlash = true,
    -- frames for keyboard UI
    showFrames = true,
    frameColor = { 0, 0, 0, 1 },
    hideDefaultFrames = false,
    -- arrow and quick slot display style
    showArrow = false,
    -- Use the default ZO ActionBar weapon swap control instead of the custom FAB arrow
    useDefaultWeaponSwap = false,
    -- The default control is centered between the bars because of our bar offsets, set false to do our custom repositioning of this swap control
    centerDefaultWeaponSwap = true,
    arrowColor = { 0.85, 0.85, 0.85, 1 },
    moveQS = true,
    -- action bar scale and position
    abScaling =
    {
        kb = { enable = false, scale = 100 },
        gp = { enable = false, scale = 100 },
    },
    ultScaling =
    {
        kb = { enable = false, scale = 100 },
        gp = { enable = false, scale = 100 },
    },
    qsScaling =
    {
        kb = { enable = false, scale = 100 },
        gp = { enable = false, scale = 100 },
    },
    abMove =
    {                                                                    -- y = -(default + adjusted) anchor offset
        kb = { enable = false, x = 0, y = -22, prevX = 0, prevY = -22 }, -- y =      -( 0 + 22)
        gp = { enable = false, x = 0, y = -88, prevX = 0, prevY = -88 }, -- default HUD position
    },
    showDeath = false,
    hideInactiveSlots = false,
    -- compatibility
    perfectWeave = false,
    -- debug
    debug = false,
    debugAll = false,
    debugVerbose = false,
}

FancyActionBar.defaultAbilityConfigProfileName = "Default"
FancyActionBar.emptyStackList = {}

FancyActionBar.specialHotbar =
{
    [HOTBAR_CATEGORY_TEMPORARY] = true,
    [HOTBAR_CATEGORY_DAEDRIC_ARTIFACT] = true,
}

FancyActionBar.dropCalloutValidityByActionType =
{
    [ACTION_TYPE_ABILITY] = IsValidAbilityForSlot,
    [ACTION_TYPE_CRAFTED_ABILITY] = IsValidCraftedAbilityForSlot,
}

FancyActionBar.gamepadConstants =
{
    anchor = ZO_Anchor:New(BOTTOM, GuiRoot, BOTTOM, 0, -25),
    dimensions = 73,
    flipCardSize = 70,
    ultFlipCardSize = 70,
    abilitySlotWidth = 73,
    buttonTextOffsetY = 74,
    actionBarOffset = -48,
    attributesOffset = -141,
    width = 720,
    rootHeight = 145,
    sideGap = 39, -- from logical row edge to each side slot, accounting for the visible frame
    anchorOffsetY = -25,
    ultimateSlotOffsetX = 9, -- 65,
    ultSize = 73,
    quickslotOffsetX = 0,
    bindingTextOnUlt = false,
    showKeybindBG = false,
    buttonTemplate = "FAB_ActionButton_Gamepad_Template",
    ultButtonTemplate = "FAB_UltimateActionButton_Gamepad_Template",
    overlayTemplate = "FAB_ActionButtonOverlay_Gamepad_Template",
    ultOverlayTemplate = "FAB_UltimateButtonOverlay_Gamepad_Template",
    qsOverlayTemplate = "FAB_QuickSlotOverlay_Gamepad_Template",
    swapAnimationSize = 70,
    quickSlotAnchor = { base = 2, multiplySlotCount = true },
    ultimateSpacing = { baseX = 8, baseGap = 7, companionExtraX = 2, ultWidth = 73 },
}

FancyActionBar.keyboardConstants =
{
    anchor = ZO_Anchor:New(BOTTOM, GuiRoot, BOTTOM, 0, 0),
    dimensions = 50,
    flipCardSize = 47,
    ultFlipCardSize = 47,
    abilitySlotWidth = 50,
    buttonTextOffsetY = 62,
    actionBarOffset = -22,
    attributesOffset = -112,
    width = 483,
    anchorOffsetY = 0,
    ultimateSlotOffsetX = 8, -- 12,
    ultSize = 50,
    quickslotOffsetX = 0,
    bindingTextOnUlt = false,
    showKeybindBG = false,
    buttonTemplate = "FAB_ActionButton_Keyboard_Template",
    ultButtonTemplate = "FAB_UltimateActionButton_Keyboard_Template",
    overlayTemplate = "FAB_ActionButtonOverlay_Keyboard_Template",
    ultOverlayTemplate = "FAB_UltimateButtonOverlay_Keyboard_Template",
    qsOverlayTemplate = "FAB_QuickSlotOverlay_Keyboard_Template",
    swapAnimationSize = 47,
    quickSlotAnchor = { base = 5, multiplySlotCount = false },
    ultimateSpacing = { trailing = -2 },
}

FancyActionBar.ultimateButtonStyle =
{ -- TODO make back bar ult button to display duration.
    type = ACTION_BUTTON_TYPE_VISIBLE,
    template = "ZO_UltimateActionButton",
    showBinds = false,
    parentBar = "",
}

-- UI mode: 1 = keyboard, 2 = gamepad.
-- SV stores persisted settings with per-mode keys (SvKey, e.g. fontNameKB).
-- constants is the runtime snapshot for the active mode; menu setFuncs write SV
-- always and patch constants when constants.mode matches the panel being edited.
local modeSuffix = { [1] = "KB", [2] = "GP" }
local modeScaleKey = { [1] = "kb", [2] = "gp" }

function FancyActionBar.SvKey(base, mode)
    return base .. modeSuffix[mode]
end

function FancyActionBar.CurrentMode()
    local c = FancyActionBar.constants
    if c then
        return c.mode
    end
    return FancyActionBar.GetUIMode()
end

local function mapSection(sv, mode, fields)
    local section = {}
    for key, base in pairs(fields) do
        section[key] = sv[FancyActionBar.SvKey(base, mode)]
    end
    return section
end

local durationFields = { font = "fontName", size = "fontSize", outline = "fontType", y = "timeY", frontOffset = "timeFrontOffset", backOffset = "timeBackOffset", color = "timeColor" }
local stackFields = { font = "fontNameStack", size = "fontSizeStack", outline = "fontTypeStack", x = "stackX", y = "stackY", color = "stackColor" }
local targetFields = { font = "fontNameTarget", size = "fontSizeTarget", outline = "fontTypeTarget", x = "targetX", y = "targetY", color = "targetColor" }
local ultDurationFields = { show = "ultShow", font = "ultName", size = "ultSize", outline = "ultType", x = "ultX", y = "ultY", color = "ultColor" }
local ultValueFields =
{
    show = "ultValueEnable",
    mode = "ultValueMode",
    font = "ultValueName",
    size = "ultValueSize",
    outline = "ultValueType",
    x = "ultValueX",
    y = "ultValueY",
    color = "ultValueColor",
    threshold = "ultValueThreshold",
    usableThresholdColor = "ultUsableThresholdColor",
    usableColor = "ultUsableValueColor",
    maxColor = "ultMaxValueColor",
}
local ultCompanionFields = { show = "ultValueEnableCompanion", mode = "ultValueModeCompanion", x = "ultValueCompanionX", y = "ultValueCompanionY" }
local qsFields =
{
    show = "qsTimerEnable",
    font = "qsName",
    size = "qsSize",
    outline = "qsType",
    x = "qsX",
    y = "qsY",
    color = "qsColor",
    stackFont = "qsStackName",
    stackSize = "qsStackSize",
    stackOutline = "qsStackType",
    stackColor = "qsStackColor",
}

--- User layout offsets for the active UI mode.
--- @param vars table
--- @param mode integer
--- @return table
function FancyActionBar.BuildLayout(vars, mode)
    local barX = vars[FancyActionBar.SvKey("barXOffset", mode)] or 0
    local barY = vars[FancyActionBar.SvKey("barYOffset", mode)] or 0
    return
    {
        quickSlot = { x = vars[FancyActionBar.SvKey("quickSlotCustomXOffset", mode)] or 0, y = vars[FancyActionBar.SvKey("quickSlotCustomYOffset", mode)] or 0 },
        ultimate = { x = vars[FancyActionBar.SvKey("ultimateSlotCustomXOffset", mode)] or 0, y = vars[FancyActionBar.SvKey("ultimateSlotCustomYOffset", mode)] or 0 },
        bar = { x = barX, y = barY, halfX = barX / 2, halfY = barY / 2 },
    }
end

--- Returns runtime constants for the given mode and style template.
--- @param mode number 1 for keyboard, 2 for gamepad
--- @param vars table the saved variables
--- @param style table the style table
--- @return table
function FancyActionBar.UpdateConstants(mode, vars, style)
    local scaleKey = modeScaleKey[mode]
    local ultScaling = vars.ultScaling or FancyActionBar.defaultSettings.ultScaling
    local qsScaling = vars.qsScaling or FancyActionBar.defaultSettings.qsScaling
    local c =
    {
        mode = mode,
        isGamepad = mode == 2,
        duration = mapSection(vars, mode, durationFields),
        stacks = mapSection(vars, mode, stackFields),
        targets = mapSection(vars, mode, targetFields),
        ult =
        {
            duration = mapSection(vars, mode, ultDurationFields),
            value = mapSection(vars, mode, ultValueFields),
            companion = mapSection(vars, mode, ultCompanionFields),
        },
        qs = mapSection(vars, mode, qsFields),
        abScale = { enable = vars.abScaling[scaleKey].enable, scale = vars.abScaling[scaleKey].scale },
        ultScale = { enable = ultScaling[scaleKey].enable, scale = ultScaling[scaleKey].scale },
        qsScale = { enable = qsScaling[scaleKey].enable, scale = qsScaling[scaleKey].scale },
        move = { enable = vars.abMove[scaleKey].enable, x = vars.abMove[scaleKey].x, y = vars.abMove[scaleKey].y },
        abilitySlot = { offsetX = vars[FancyActionBar.SvKey("abilitySlotOffsetX", mode)] },
        layout = FancyActionBar.BuildLayout(vars, mode),
        scaled = {},
        style = style,
    }

    c.hideOnNoTargetGlobal = FancyActionBar.GetHideOnNoTargetGlobalSetting()
    c.hideOnNoTargetList = FancyActionBar.GetHideOnNoTargetList()
    c.noTargetFade = FancyActionBar.GetNoTargetFade()
    c.noTargetAlpha = FancyActionBar.GetNoTargetAlpha()
    c.update = FancyActionBar.RefreshUpdateConfiguration()
    return c
end
