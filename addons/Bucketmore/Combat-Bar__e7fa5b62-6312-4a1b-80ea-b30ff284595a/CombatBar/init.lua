--- @class (partial) CombatBar
--- @field __index CombatBar
--- @field constants CombatBarConstants
CombatBar = {}
CombatBar.__index = CombatBar

--- @class (partial) CombatBar
local CombatBar = CombatBar

CombatBar.variableVersion = 1

CombatBar.defaultCharacter =
{
    -- for character specific ability tracking
    useAccountWide = true,

    configChanges = {},
    configProfiles = {},
    selectedConfigProfile = 1,
    nextConfigProfileId = 1,
    dynamicAbilityConfig = false,

    effectWidgets = {},
    effectWidgetActiveAlphaDefault = 1,
    effectWidgetInactiveAlphaDefault = 0,
    effectWidgetsLocked = true,

    hideOnNoTargetGlobal = false,
    hideOnNoTargetList = {},

    noTargetFade = false,
    noTargetAlpha = 90,
    debuffConfigUpgraded = false,
}
CombatBar.defaultSettings =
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

    -- リソース残量の警告音
    warnMagicka = true,
    warnStamina = true,
    warnHealth = true,
    warnThresholdMagicka = 20,
    warnThresholdStamina = 20,
    warnThresholdHealth = 30,
    warnSoundMagicka = "スキル失敗音",
    warnSoundStamina = "エラー音",
    warnSoundHealth = "決闘の境界警告",
    warnCombatOnly = true,

    -- バー切り替え音
    swapSoundOn = false,
    swapSoundFront = "クエスト受注",
    swapSoundBack = "クエスト完了",

    externalBuffs = false,
    externalBlackListRun = false,
    externalBlackList = {},
    effectWidgets = {},
    effectWidgetActiveAlphaDefault = 1,
    effectWidgetInactiveAlphaDefault = 0,
    effectWidgetsLocked = true,

    multiTargetBlackListRun = false,
    multiTargetBlacklist = {},

    advancedDebuff = false,
    keepLastTarget = true,
    debuffConfigUpgraded = false,

    hideOnNoTargetGlobal = false,
    hideOnNoTargetList = {},

    noTargetFade = false,
    noTargetAlpha = 90,
    applyActionBarSkillStyles = true,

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
    showHighlight = true,
    highlightColor = { 0, 1, 0, 0.7 },
    highlightExpire = false,
    highlightExpireColor = { 1, 0, 0, 0.7 },
    toggledHighlight = true,
    toggledColor = { 1, 1, 1, 0.7 },
    abilitySlotOffsetXKB = 2,
    barXOffsetKB = 0,
    barYOffsetKB = 0,
    abilitySlotOffsetXGP = 10,
    barXOffsetGP = 0,
    barYOffsetGP = 0,
    moveHealthBar = true,
    moveResourceBars = ZO_IsConsoleOrGameCoreUI(),
    moveBuffs = ZO_IsConsoleOrGameCoreUI(),
    moveSynergy = ZO_IsConsoleOrGameCoreUI(),
    forceReposition = false,
    forceAzurahMover = false,

    -- inactive bar visibility
    alphaInactive = 20,
    desaturationInactive = 50,
    tintInactive = { 1, 1, 1, 1 },
    overlayFrameAlphaInactive = 100,
    overlayBgAlphaInactive = 100,
    -- active bar visibility
    applyActiveBarAlpha = false,
    applyActiveBarDesaturation = false,
    applyActiveBarTint = false,
    alphaUsable = 100,
    alphaUnusable = 57,
    desatUsable = 0,
    desatUnusable = 100,
    tintUsable = { 1, 1, 1, 1 },
    tintUnusable = { 0.3, 0.3, 0.3, 1 },
    overlayFrameAlphaActive = 100,
    overlayBgAlphaActive = 100,
    -- timer display settings
    delayFade = true,
    fadeDelay = 2,
    showDecimal = "Expire",
    showDecimalStart = 2,
    showExpire = true,
    showExpireStart = 2,
    expireColor = { 1, 1, 0 },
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
    stackColorKB = { 1, 0.8, 0 },
    -- targets
    fontNameTargetKB = "Univers 67",
    fontSizeTargetKB = 20,
    fontTypeTargetKB = "thick-outline",
    targetXKB = 3,
    targetYKB = 1,
    targetColorKB = { 1, 0.8, 0 },
    -- ult duration
    ultShowKB = true,
    ultNameKB = "Univers 67",
    ultSizeKB = 24,
    ultTypeKB = "thick-outline",
    ultXKB = 37,
    ultYKB = 0,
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
    ultUsableThresholdColorKB = { 1, 0.8, 0 },
    ultUsableValueColorKB = { 0, 1, 0 },
    ultMaxValueColorKB = { 1, 0, 0 },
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
    qsColorKB = { 1, 0.5, 0.2 },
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
    fontSizeGP = 34,
    fontTypeGP = "thick-outline",
    timeYGP = 0,
    timeFrontOffsetGP = 0,
    timeBackOffsetGP = 0,
    timeColorGP = { 1, 1, 1 },
    -- stacks
    fontNameStackGP = "Univers 67",
    fontSizeStackGP = 22,
    fontTypeStackGP = "thick-outline",
    stackXGP = 37,
    stackYGP = 1,
    stackColorGP = { 1, 0.8, 0 },
    -- targets
    fontNameTargetGP = "Univers 67",
    fontSizeTargetGP = 22,
    fontTypeTargetGP = "thick-outline",
    targetXGP = 3,
    targetYGP = 1,
    targetColorGP = { 1, 0.8, 0 },
    -- ult
    ultShowGP = true,
    ultNameGP = "Univers 67",
    ultSizeGP = 40,
    ultTypeGP = "thick-outline",
    ultXGP = 70,
    ultYGP = 0,
    ultColorGP = { 1, 1, 1 },
    ultimateSlotCustomXOffsetKB = 0,
    ultimateSlotCustomYOffsetKB = 0,
    ultimateSlotCustomXOffsetGP = 0,
    ultimateSlotCustomYOffsetGP = 0,
    -- ult value
    ultValueEnableGP = true,
    ultValueModeGP = 1,
    ultValueNameGP = "Univers 67",
    ultValueSizeGP = 22,
    ultValueTypeGP = "outline",
    ultValueXGP = -2,
    ultValueYGP = -5,
    ultValueColorGP = { 1, 1, 1 },
    ultValueThresholdGP = 0.9,
    ultUsableThresholdColorGP = { 1, 0.8, 0 },
    ultUsableValueColorGP = { 0, 1, 0 },
    ultMaxValueColorGP = { 1, 0, 0 },
    ultFillFrameAlpha = 1,
    ultFillBarAlpha = 1,
    -- companion
    ultValueEnableCompanionGP = true,
    ultValueModeCompanionGP = 1,
    ultValueCompanionXGP = 0,
    ultValueCompanionYGP = 0,
    -- quick slot
    qsTimerEnableGP = true,
    qsNameGP = "Univers 67",
    qsSizeGP = 34,
    qsTypeGP = "outline",
    qsXGP = 0,
    qsYGP = 10,
    qsColorGP = { 1, 0.5, 0.2 },
    qsStackNameGP = "Univers 67",
    qsStackSizeGP = 18,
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
    showArrow = true,
    -- Use the default ZO ActionBar weapon swap control instead of the custom FAB arrow
    useDefaultWeaponSwap = false,
    -- The default control is centered between the bars because of our bar offsets, set false to do our custom repositioning of this swap control
    centerDefaultWeaponSwap = true,
    arrowColor = { 0, 1, 0, 1 },
    -- 矢印の代わりにキャラ画像(表バー=ジャンプ、裏バー=座り込み)を表示する
    useCharaArrow = true,
    charaSize = 128,
    charaOffsetX = 0,
    charaOffsetY = 0,
    moveQS = true,
    -- global cooldown tracker
    gcd =
    {
        enable = false,
        combatOnly = false,
        x = 1000,
        y = 1000,
        sizeX = 50,
        sizeY = 50,
        fillColor = { 0.2, 0.6, 1, 1 },
        frameColor = { 0, 0, 0, 1 },
    },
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
        gp = { enable = false, x = 0, y = -75, prevX = 0, prevY = -75 }, -- y =      -(25 + 52)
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
CombatBar.strings =
{
    -- outdated and mostly unused. will make settings more manageable eventually.

    -- submenu names
    subGeneral = GetString(CBAR_SUBMENU_GENERAL),
    subCustomUI = GetString(CBAR_SUBMENU_CUSTOMUI),
    subTimer = GetString(CBAR_SUBMENU_TIMER),
    subTimerKB = GetString(CBAR_SUBMENU_TIMERKB),
    subDecimals = GetString(CBAR_SUBMENU_DECIMALS),
    subMisc = GetString(CBAR_SUBMENU_MISC),

    -- submenu descriptions
    subTimerDesc = GetString(CBAR_SUBMENU_TIMER_DESC),
    subTimerKBDesc = GetString(CBAR_SUBMENU_TIMERKB_DESC),
    subStackKBDesc = GetString(CBAR_SUBMENU_STACKKB_DESC),
    subTargetKBDesc = GetString(CBAR_SUBMENU_TARGETKB_DESC),

    -- submenu category titles
    catBBVisual = GetString(CBAR_CAT_BBVISUAL),
    catFBVisual = GetString(CBAR_CAT_FBVISUAL),
    catHotkey = GetString(CBAR_CAT_HOTKEY),
    catFrames = GetString(CBAR_CAT_FRAMES),
    catHighlight = GetString(CBAR_CAT_HIGHLIGHT),
    catArrow = GetString(CBAR_CAT_ARROW),
    catDebug = GetString(CBAR_CAT_DEBUG),

    -- submenu category descriptions
    catFramesDesc = GetString(CBAR_CAT_FRAMES_DESC),
    catArrowDesc = GetString(CBAR_CAT_ARROW_DESC),

    -- settings names and tooltips
    -- inactive bar
    alphaName = GetString(CBAR_ALPHA_NAME),
    alphaTT = GetString(CBAR_ALPHA_TT),
    desatName = GetString(CBAR_DESAT_NAME),
    desatTT = GetString(CBAR_DESAT_TT),
    tintInactiveName = GetString(CBAR_TINT_INACTIVE_NAME),
    tintInactiveTT = GetString(CBAR_TINT_INACTIVE_TT),

    -- active bar
    applyActiveBarAlphaName = GetString(CBAR_APPLY_ACTIVE_ALPHA_NAME),
    applyActiveBarAlphaTT = GetString(CBAR_APPLY_ACTIVE_ALPHA_TT),
    applyActiveBarDesaturationName = GetString(CBAR_APPLY_ACTIVE_DESAT_NAME),
    applyActiveBarDesaturationTT = GetString(CBAR_APPLY_ACTIVE_DESAT_TT),
    alphaUsableName = GetString(CBAR_ALPHA_USABLE_NAME),
    alphaUsableTT = GetString(CBAR_ALPHA_USABLE_TT),
    alphaUnusableName = GetString(CBAR_ALPHA_UNUSABLE_NAME),
    alphaUnusableTT = GetString(CBAR_ALPHA_UNUSABLE_TT),
    desatUsableName = GetString(CBAR_DESAT_USABLE_NAME),
    desatUsableTT = GetString(CBAR_DESAT_USABLE_TT),
    desatUnusableName = GetString(CBAR_DESAT_UNUSABLE_NAME),
    desatUnusableTT = GetString(CBAR_DESAT_UNUSABLE_TT),
    applyActiveBarTintName = GetString(CBAR_APPLY_ACTIVE_TINT_NAME),
    applyActiveBarTintTT = GetString(CBAR_APPLY_ACTIVE_TINT_TT),
    tintUsableName = GetString(CBAR_TINT_USABLE_NAME),
    tintUsableTT = GetString(CBAR_TINT_USABLE_TT),
    tintUnusableName = GetString(CBAR_TINT_UNUSABLE_NAME),
    tintUnusableTT = GetString(CBAR_TINT_UNUSABLE_TT),
    overlayFrameActiveName = GetString(CBAR_OVERLAY_FRAME_ACTIVE_NAME),
    overlayBgActiveName = GetString(CBAR_OVERLAY_BG_ACTIVE_NAME),
    overlayFrameInactiveName = GetString(CBAR_OVERLAY_FRAME_INACTIVE_NAME),
    overlayBgInactiveName = GetString(CBAR_OVERLAY_BG_INACTIVE_NAME),
    buttonBackdropAlphaTT = GetString(CBAR_BUTTON_BACKDROP_ALPHA_TT),
    frameBorderAlphaTT = GetString(CBAR_FRAME_BORDER_ALPHA_TT),

    -- keybinds
    hotkeyName = GetString(CBAR_HOTKEY_NAME),
    hotkeyTT = GetString(CBAR_HOTKEY_TT),

    -- button frames
    frameName = GetString(CBAR_FRAME_NAME),
    frameTT = GetString(CBAR_FRAME_TT),
    frameColor = GetString(CBAR_FRAME_COLOR),

    -- highlight
    highlightName = GetString(CBAR_HIGHLIGHT_NAME),
    highlightTT = GetString(CBAR_HIGHLIGHT_TT),
    highlightColor = GetString(CBAR_HIGHLIGHT_COLOR),

    -- arrow
    arrowName = GetString(CBAR_ARROW_NAME),
    arrowTT = GetString(CBAR_ARROW_TT),
    arrowColor = GetString(CBAR_ARROW_COLOR),
    arrowAdjustQSName = GetString(CBAR_ARROW_ADJUSTQS_NAME),
    arrowAdjustQSTT = GetString(CBAR_ARROW_ADJUSTQS_TT),

    -- KB UI tooltips
    timerFontKBTT = GetString(CBAR_TIMER_FONTKB_TT),
    timerStyleKBTT = GetString(CBAR_TIMER_STYLEKB_TT),
    stackFontKBTT = GetString(CBAR_STACK_FONTKB_TT),
    stackStyleKBTT = GetString(CBAR_STACK_STYLEKB_TT),
    targetFontKBTT = GetString(CBAR_TARGET_FONTKB_TT),
    targetStyleKBTT = GetString(CBAR_TARGET_STYLEKB_TT),

    -- GP UI tooltips
    timerFontGPTT = GetString(CBAR_TIMER_FONTGP_TT),
    timerStyleGPTT = GetString(CBAR_TIMER_STYLEGP_TT),
    stackFontGPTT = GetString(CBAR_STACK_FONTGP_TT),
    stackStyleGPTT = GetString(CBAR_STACK_STYLEGP_TT),
    targetFontGPTT = GetString(CBAR_TARGET_FONTGP_TT),
    targetStyleGPTT = GetString(CBAR_TARGET_STYLEGP_TT),

    -- timer for both KB and GP
    timerFont = GetString(CBAR_TIMER_FONT),
    timerSize = GetString(CBAR_TIMER_SIZE),
    timerStyle = GetString(CBAR_TIMER_STYLE),
    timerYName = GetString(CBAR_TIMER_Y_NAME),
    timerYTT = GetString(CBAR_TIMER_Y_TT),

    -- stacks for both KB and GP
    stackFont = GetString(CBAR_STACK_FONT),
    stackSize = GetString(CBAR_STACK_SIZE),
    stackStyle = GetString(CBAR_STACK_STYLE),
    stackXName = GetString(CBAR_STACK_X_NAME),
    stackXTT = GetString(CBAR_STACK_X_TT),

    -- targets for both KB and GP
    targetFont = GetString(CBAR_TARGET_FONT),
    targetSize = GetString(CBAR_TARGET_SIZE),
    targetStyle = GetString(CBAR_TARGET_STYLE),
    targetXName = GetString(CBAR_TARGET_X_NAME),
    targetXTT = GetString(CBAR_TARGET_X_TT),

    -- timer decimals and expiration color
    decimalChoiceName = GetString(CBAR_DECIMAL_CHOICE_NAME),
    decimalChoiceTT = GetString(CBAR_DECIMAL_CHOICE_TT),
    decimalTholdName = GetString(CBAR_DECIMAL_THOLD_NAME),
    decimalTholdTT = GetString(CBAR_DECIMAL_THOLD_TT),

    expireName = GetString(CBAR_EXPIRE_NAME),
    expireTT = GetString(CBAR_EXPIRE_TT),
    expireTholdName = GetString(CBAR_EXPIRE_THOLD_NAME),
    expireTholdTT = GetString(CBAR_EXPIRE_THOLD_TT),
    expirecolor = GetString(CBAR_EXPIRE_COLOR),

    -- debug
    dbgName = GetString(CBAR_DBG_NAME),
    dbgTT = GetString(CBAR_DBG_TT),

    -- disclaimer
    disclaimer = GetString(CBAR_DISCLAIMER),
}

CombatBar.defaultAbilityConfigProfileName = "Default"
CombatBar.emptyStackList = {}

CombatBar.specialHotbar =
{
    [HOTBAR_CATEGORY_TEMPORARY] = true,
    [HOTBAR_CATEGORY_DAEDRIC_ARTIFACT] = true,
}

CombatBar.dropCalloutValidityByActionType =
{
    [ACTION_TYPE_ABILITY] = IsValidAbilityForSlot,
    [ACTION_TYPE_CRAFTED_ABILITY] = IsValidCraftedAbilityForSlot,
}

CombatBar.gamepadConstants =
{
    anchor = ZO_Anchor:New(BOTTOM, GuiRoot, BOTTOM, 0, -25),
    dimensions = 64,
    flipCardSize = 61,
    ultFlipCardSize = 67,
    abilitySlotWidth = 64,
    buttonTextOffsetY = 80,
    actionBarOffset = -52,
    attributesOffset = -152,
    width = 606,
    anchorOffsetY = -25,
    ultimateSlotOffsetX = 12, -- 65,
    ultSize = 70,
    quickslotOffsetX = 0,
    bindingTextOnUlt = false,
    showKeybindBG = false,
    buttonTemplate = "CB_ActionButton_Gamepad_Template",
    ultButtonTemplate = "CB_UltimateActionButton_Gamepad_Template",
    overlayTemplate = "CB_ActionButtonOverlay_Gamepad_Template",
    ultOverlayTemplate = "CB_UltimateButtonOverlay_Gamepad_Template",
    qsOverlayTemplate = "CB_QuickSlotOverlay_Gamepad_Template",
    swapAnimationSize = 61,
    quickSlotAnchor = { base = 2, multiplySlotCount = true },
    ultimateSpacing = { baseX = 10, baseGap = 10, companionExtraX = 20, ultWidth = 65 },
}

CombatBar.keyboardConstants =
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
    buttonTemplate = "CB_ActionButton_Keyboard_Template",
    ultButtonTemplate = "CB_UltimateActionButton_Keyboard_Template",
    overlayTemplate = "CB_ActionButtonOverlay_Keyboard_Template",
    ultOverlayTemplate = "CB_UltimateButtonOverlay_Keyboard_Template",
    qsOverlayTemplate = "CB_QuickSlotOverlay_Keyboard_Template",
    swapAnimationSize = 47,
    quickSlotAnchor = { base = 5, multiplySlotCount = false },
    ultimateSpacing = { trailing = -2 },
}

CombatBar.ultimateButtonStyle =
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

function CombatBar.SvKey(base, mode)
    return base .. modeSuffix[mode]
end

function CombatBar.CurrentMode()
    local c = CombatBar.constants
    if c then
        return c.mode
    end
    return CombatBar.GetUIMode()
end

local function mapSection(sv, mode, fields)
    local section = {}
    for key, base in pairs(fields) do
        section[key] = sv[CombatBar.SvKey(base, mode)]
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
function CombatBar.BuildLayout(vars, mode)
    local barX = vars[CombatBar.SvKey("barXOffset", mode)] or 0
    local barY = vars[CombatBar.SvKey("barYOffset", mode)] or 0
    return
    {
        quickSlot = { x = vars[CombatBar.SvKey("quickSlotCustomXOffset", mode)] or 0, y = vars[CombatBar.SvKey("quickSlotCustomYOffset", mode)] or 0 },
        ultimate = { x = vars[CombatBar.SvKey("ultimateSlotCustomXOffset", mode)] or 0, y = vars[CombatBar.SvKey("ultimateSlotCustomYOffset", mode)] or 0 },
        bar = { x = barX, y = barY, halfX = barX / 2, halfY = barY / 2 },
    }
end

--- Returns runtime constants for the given mode and style template.
--- @param mode number 1 for keyboard, 2 for gamepad
--- @param vars table the saved variables
--- @param style table the style table
--- @return table
function CombatBar.UpdateConstants(mode, vars, style)
    local scaleKey = modeScaleKey[mode]
    local ultScaling = vars.ultScaling or CombatBar.defaultSettings.ultScaling
    local qsScaling = vars.qsScaling or CombatBar.defaultSettings.qsScaling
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
        abilitySlot = { offsetX = vars[CombatBar.SvKey("abilitySlotOffsetX", mode)] },
        layout = CombatBar.BuildLayout(vars, mode),
        scaled = {},
        style = style,
    }

    -- フォントはUnivers 67 / thick-outline固定(フォント変更はクラッシュの原因になるため廃止)
    local FONT, OUTLINE = "Univers 67", "thick-outline"
    for _, sec in ipairs({ c.duration, c.stacks, c.targets, c.ult.duration, c.ult.value, c.qs }) do
        sec.font = FONT
        sec.outline = OUTLINE
    end
    c.qs.stackFont = FONT
    c.qs.stackOutline = OUTLINE

    c.hideOnNoTargetGlobal = CombatBar.GetHideOnNoTargetGlobalSetting()
    c.hideOnNoTargetList = CombatBar.GetHideOnNoTargetList()
    c.noTargetFade = CombatBar.GetNoTargetFade()
    c.noTargetAlpha = CombatBar.GetNoTargetAlpha()
    c.update = CombatBar.RefreshUpdateConfiguration()
    return c
end
