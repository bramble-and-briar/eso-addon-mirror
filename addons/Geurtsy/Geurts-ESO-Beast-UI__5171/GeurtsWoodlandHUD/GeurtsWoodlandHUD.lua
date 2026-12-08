local hud = GeurtsWoodlandHUD
local ADDON = "GeurtsWoodlandHUD"
local DISPLAY_NAME = "Geurts ESO Beast UI"
local HUD_CLICK_SOUND = SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.DEFAULT_CLICK or "Click"
local ATTRIBUTE_TEXTURE = "/GeurtsWoodlandHUD/AttributeBars.dds"
local PLAYER = "player"
local ESO_PLUS_BUFF = 63601
local RECALL_BUFF = 21676
local ESO_PLUS_ICON = "/esoui/art/icons/store_esoplus_01.dds"
local RECALL_ICON = "/esoui/art/icons/ability_mage_025.dds"
local LONG_BUFF_SECONDS = 15 * 60
local BUFF_GAP = 4
local WM = WINDOW_MANAGER
local POWER_HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH
local POWER_MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA
local POWER_STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA
local POWER_MOUNT = COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA
local QUICKSLOT_CATEGORY = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local QUICK_SLOTS = ACTION_BAR_UTILITY_BAR_SIZE
local QUICK_GAP = 8
local QUICKSLOT_BINDING_PREFIX = "GEURTS_WOODLAND_QUICKSLOT_"
local BANDITS_QUICKSLOT_ORDER = {4, 3, 2, 1, 8, 7, 5, 6}
local ACTIVE_SLOT_SIZE = 46
local SKILL_SLOTS, SKILL_SLOT_GAP = 6, 5
local SKILL_PANEL_PADDING = 8
local SKILL_KEY_HEIGHT = 14
local SKILL_PRESS_MS = 220
local SKILL_DURATION_BAR_INSET = 2
local skillMotion = {
    previewUpdate = ADDON .. "SkillDurationPreview",
    previewButton = ADDON .. "SkillDurationPreviewButton",
    shrinkSeconds = 0.16, previewSeconds = 5, states = {},
    weaponFadeSeconds = 0.24, weaponFades = {},
    floats = {
        cards = {}, pending = {}, sources = {}, updateName = ADDON .. "SkillExpiryFloats",
        width = 294, height = 50,
    },
}
local RESOURCE_SIDE_WIDTH = 128
local RESOURCE_HEALTH_WIDTH = 208
local RESOURCE_GAP = 8
local PLAYER_INSET = 9
local PLAYER_NAME_HEIGHT = 22
local RESOURCE_PANEL_HEIGHT = 82
local GROUP_CARD_WIDTH, GROUP_CARD_HEIGHT = 216, 48
local GROUP_COLUMN_GAP, GROUP_ROW_GAP = 6, 5
local GROUP_HEADING_HEIGHT, GROUP_ROWS_PER_COLUMN = 24, 4
local GROUP_WIDTH = 3 * GROUP_CARD_WIDTH + 2 * GROUP_COLUMN_GAP
local groupActions = { dialog = ADDON .. "RemoveGroupMember" }
local HEALTH_ALERT_PERIOD = 1.25
local RESOURCE_ALERT_COLORS = {
    [POWER_MAGICKA] = {r = 0.20, g = 0.53, b = 1},
    [POWER_STAMINA] = {r = 0.74, g = 0.36, b = 1},
}
local GROUP_PREVIEW_UPDATE = ADDON .. "GroupAlertPreview"
local GROUP_PREVIEW_BUTTON = ADDON .. "GroupAlertPreviewButton"
local PLAYER_ALERT_PREVIEW_UPDATE = ADDON .. "PlayerAlertPreview"
local PLAYER_ALERT_PREVIEW_BUTTON = ADDON .. "PlayerAlertPreviewButton"
local indicatorLayout = { width = 360, inset = 9, statusX = 93, matrixPaddingX = 8, matrixPaddingY = 6 }
indicatorLayout.target = {
    unitTag = "reticleover", upkeepGap = 8, combatTop = 1, padding = 18,
    healthWidth = 142, percentWidth = 37, baseHeight = 50, detailHeight = 18,
    friendlyHealthColor = {0.11, 0.48, 0.24, 1},
    reactions = {
        [UNIT_REACTION_FRIENDLY] = {"Friendly", "green"},
        [UNIT_REACTION_NPC_ALLY] = {"Friendly", "green"},
        [UNIT_REACTION_PLAYER_ALLY] = {"Friendly", "green"},
        [UNIT_REACTION_COMPANION] = {"Friendly", "green"},
        [UNIT_REACTION_NEUTRAL] = {"Neutral", "yellow"},
        [UNIT_REACTION_HOSTILE] = {"Hostile", "red"},
    },
    difficulties = {
        [MONSTER_DIFFICULTY_EASY] = "Easy", [MONSTER_DIFFICULTY_NORMAL] = "Normal",
        [MONSTER_DIFFICULTY_HARD] = "Hard", [MONSTER_DIFFICULTY_DEADLY] = "Deadly",
    },
}
local cursorHotkey = { action = "TOGGLE_HUD_UI" }
local FONT = "$(MEDIUM_FONT)|%d|soft-shadow-thin"
local BOLD = "$(BOLD_FONT)|%d|soft-shadow-thin"

-- Provisioning effect IDs, cross-checked against LibFoodDrinkBuff v19. XP buffs are excluded.
local FOOD_EFFECT_IDS = {}
for _, id in ipairs({
    17407, 17577, 17581, 17608, 17614, 61218, 61255, 61257, 61259, 61260,
    61261, 61294, 61322, 61325, 61328, 61335, 61340, 61341, 61344, 61345,
    61350, 66124, 66125, 66127, 66128, 66129, 66130, 66131, 66132, 66136,
    66137, 66140, 66141, 66551, 66568, 66576, 66586, 66590, 66594, 68411,
    68412, 68413, 68416, 72816, 72819, 72822, 72824, 72956, 72957, 72959,
    72960, 72961, 72962, 72965, 72968, 72971, 84678, 84681, 84700, 84704,
    84709, 84720, 84725, 84731, 84732, 84733, 84735, 84736, 85484, 85497,
    86559, 86560, 86673, 86674, 86677, 86678, 86746, 86747, 86749, 86787,
    86789, 86791, 89955, 89957, 89971, 92433, 92435, 92437, 92474, 92476,
    92477, 100488, 100498, 100502, 107748, 107789, 127531, 127537, 127572, 127578,
    127596, 127619, 127736, 148633, 267468,
}) do
    FOOD_EFFECT_IDS[id] = true
end

local COLORS = {
    text = {0.96, 0.92, 0.80, 1}, gold = {0.81, 0.69, 0.44, 1},
    muted = {0.75, 0.79, 0.65, 1}, border = {0.48, 0.44, 0.29, 1},
    panel = {0.065, 0.105, 0.085, 0.92},
    partyLeaderPanel = {0.14, 0.18, 0.13, 0.92}, partyLeaderBorder = {0.74, 0.71, 0.48, 1},
    magicka = {0.39, 0.70, 0.74, 1}, stamina = {0.67, 0.54, 0.82, 1},
    green = {0.59, 0.76, 0.38, 1}, yellow = {0.88, 0.74, 0.30, 1}, red = {0.81, 0.34, 0.26, 1},
    shield = {0.86, 0.81, 0.66, 1}, xp = {0.79, 0.61, 0.29, 1}, mount = {0.53, 0.70, 0.48, 1},
    counterBackground = {0.025, 0.035, 0.03, 0.92},
    durationText = {0.83, 1, 0.58, 1}, cooldownText = {1, 0.89, 0.62, 1},
    bevel = {1, 1, 1, 1}, meterTrack = {1, 1, 1, 1},
    primaryWeapon = {0.055, 0.27, 0.125, 0.96}, primaryWeaponEdge = {0.43, 0.85, 0.48, 1},
    backupWeapon = {0.055, 0.145, 0.34, 0.96}, backupWeaponEdge = {0.38, 0.68, 1, 1},
    floatHotkey = {1, 1, 1, 1}, floatHotkeyBackground = {0.01, 0.012, 0.015, 1},
}

skillMotion.weaponColors = {
    [HOTBAR_CATEGORY_PRIMARY] = { background = COLORS.primaryWeapon, edge = COLORS.primaryWeaponEdge },
    [HOTBAR_CATEGORY_BACKUP] = { background = COLORS.backupWeapon, edge = COLORS.backupWeaponEdge },
}

local THEMES = {
    woodland = {},
    dark = {
        [COLORS.panel] = {0.017, 0.025, 0.022, 0.97},
        [COLORS.border] = {0.24, 0.31, 0.27, 1},
        [COLORS.partyLeaderPanel] = {0.08, 0.12, 0.10, 0.97},
        [COLORS.partyLeaderBorder] = {0.46, 0.58, 0.50, 1},
        [COLORS.text] = {0.92, 0.95, 0.90, 1},
        [COLORS.muted] = {0.68, 0.76, 0.70, 1},
        [COLORS.gold] = {0.80, 0.72, 0.54, 1},
        [COLORS.counterBackground] = {0.009, 0.014, 0.012, 0.98},
        [COLORS.bevel] = {0.63, 0.74, 0.68, 1},
        [COLORS.meterTrack] = {0.60, 0.73, 0.65, 1},
    },
    matrix = {
        [COLORS.panel] = {0.013, 0.042, 0.029, 0.95},
        [COLORS.border] = {0.17, 0.46, 0.29, 1},
        [COLORS.partyLeaderPanel] = {0.06, 0.13, 0.089, 0.95},
        [COLORS.partyLeaderBorder] = {0.38, 0.78, 0.54, 1},
        [COLORS.text] = {0.89, 1, 0.93, 1},
        [COLORS.muted] = {0.58, 0.76, 0.66, 1},
        [COLORS.gold] = {0.49, 1, 0.65, 1},
        [COLORS.magicka] = {0.30, 0.79, 1, 1},
        [COLORS.green] = {0.30, 1, 0.56, 1},
        [COLORS.stamina] = {0.77, 0.96, 0.32, 1},
        [COLORS.xp] = {0.40, 0.75, 0.53, 1},
        [COLORS.mount] = {0.62, 0.84, 0.38, 1},
        [COLORS.counterBackground] = {0.01, 0.035, 0.021, 0.98},
        [COLORS.bevel] = {0.41, 0.74, 0.54, 1},
        [COLORS.meterTrack] = {0.42, 0.70, 0.53, 1},
        [COLORS.primaryWeapon] = {0.017, 0.077, 0.043, 0.97},
        [COLORS.primaryWeaponEdge] = {0.38, 0.95, 0.55, 1},
        [COLORS.backupWeapon] = {0.013, 0.065, 0.063, 0.97},
        [COLORS.backupWeaponEdge] = {0.35, 0.84, 0.73, 1},
    },
}

local DEFAULTS = {
    hudTheme = "matrix",
    enabled = true, geurtsyMode = true, lockHudLayout = false, autoArrangeHud = true, showPlayerName = false, showAttributes = true, showGroup = true, showBuffs = true,
    geurtsyTransitionMs = 360, geurtsyScale = 100, geurtsyChatHeightPercent = 150, geurtsyExpandedRightPanel = "loot",
    geurtsyAbilityAttributeHeightPercent = 90, geurtsyQuickslotHeightPercent = 190, geurtsyBuffHeightPercent = 100,
    geurtsyAbilityAttributeWidthPercent = 100, geurtsyQuickslotWidthPercent = 100, geurtsyBuffWidthPercent = 100,
    geurtsyLayout = {
        sizes = {
            chatHeight = 0.2977413194,
            columns = 0.156796875,
            commandsHeight = 0.0715648148,
            companionHeight = 0.0646666667,
            compassHeight = 0.039212963,
            lootHeight = 0.4248194444,
            minimapHeight = 0.308462963,
            targetHeight = 0.0643271032,
            upkeepHeight = 0.055556297,
        },
        exploration = {
            geurtsyAbilityAttributeHeightPercent = 103,
            geurtsyAbilityAttributeWidthPercent = 77,
            geurtsyBuffHeightPercent = 140,
            geurtsyQuickslotHeightPercent = 200,
            geurtsyQuickslotWidthPercent = 150,
            quickslotHeight = 0.071478588,
            quickslotWidth = 0.2678088379,
        },
        combat = {
            abilityHeight = 110,
            abilityWidth = 49,
            attributeHeight = 73,
            attributeWidth = 74,
            geurtsyQuickslotHeightPercent = 172,
            geurtsyQuickslotWidthPercent = 173,
        },
        hidden = {},
    },
    buffsCombatVisibility = "always", quickslotsCombatVisibility = "always", upkeepCombatVisibility = "always",
    skillCombatVisibility = "always", skillExpiryCombatVisibility = "always",
    questCombatVisibility = "always", lootCombatVisibility = "always", cursorCombatVisibility = "always",
    showGroupBuffs = true, showGroupClasses = true, showGroupRoles = true, hideDefaultGroup = true,
    groupMemberVisibility = "all", showOwnGroupCard = true, groupMemberSort = "eso", groupNameFormat = "character",
    showGroupTravel = true, showGroupManagement = true, showGroupHeading = true,
    showGroupLevels = true, showGroupLeaderMark = true, groupRowsPerColumn = GROUP_ROWS_PER_COLUMN,
    showAwayCompanion = true, showCompanionShield = false, showCompanionBuffs = true, companionPlacement = "first",
    hideDefaultCompanion = true, hideDefaultAttributes = true, hideDefaultBuffs = true,
    hideDefaultSkills = true, hideDefaultQuickslot = true, replaceDefaultCompass = true,
    groupHealthAlerts = true, groupHealthAlertThreshold = 40, alertDefeatedGroupMembers = true,
    groupHealthAlertFlashSpeed = 100,
    groupHealthAlertColor = {r = 1, g = 0.31, b = 0.23},
    playerHealthAlerts = true, playerHealthAlertThreshold = 40,
    playerHealthAlertGrowth = 15, playerHealthAlertFlashSpeed = 100,
    playerHealthAlertColor = {r = 1, g = 0.31, b = 0.23},
    playerMagickaAlerts = true, playerMagickaAlertThreshold = 20,
    playerStaminaAlerts = true, playerStaminaAlertThreshold = 20,
    primaryStat = "magicka",
    showSkills = true, bothSkills = true, showQuickslots = true,
    interactionPlacement = "standalone", showCursorHotkey = false,
    showDeathRecap = true, deathRecapLookbackSeconds = hud.deathRecap.defaultLookbackSeconds,
    deathRecapOpenAutomatically = true, deathRecapEventFilter = "all", deathRecapEventOrder = "newest",
    deathRecapShowEquipment = true, deathRecapShowEquipmentPieces = true, deathRecapShowSoulGems = true,
    deathRecapShowSource = true, deathRecapShowHealth = true, deathRecapShowShield = true, deathRecapShowIcons = true,
    deathRecapShowTelVar = true, deathRecapShowRespawnKeys = true, deathRecapRememberLookback = true,
    deathRecapUnlockCursor = true, deathRecapAnimate = true, deathRecapBackdropOpacity = 100, deathRecapViewportPercent = 88,
    showWayshrineQuestPicker = true, showCustomTravelConfirmation = true, showTravelQuestName = true,
    showWorldInteractionPrompt = true, showPlayerInteractionPrompt = true, showHudRespawnPrompt = true,
    useHudPlayerActions = true, showInteractionDetail = true, showInteractionKeyBadges = true, animateInteractionPrompts = true,
    showCursorSetupHint = true, showCursorHideButton = true, showCursorBindWhenBound = false,
    interactionOffsetX = 0, interactionOffsetY = 52,
    showLootLog = true, recordLoot = true, lootLogLimit = hud.lootLog.defaultLimit, lootLogEntries = {},
    recordLootItems = true, recordLootQuestItems = true, recordLootCurrency = true,
    recordLootPlayerXP = true, recordLootCompanionXP = true, recordLootLeads = true, recordLootCollectibles = true,
    lootLogPulse = true, lootLogHighlightSeconds = 12,
    lootHistoryFilter = "items", lootHistoryOrder = "newest", lootHistoryCharacterOnly = true,
    lootFollowNewRewards = false, showLootHistoryFilter = true, showLootIcons = true,
    showLootTooltips = true, showLootTooltipContext = true, showLootTooltipTimestamp = true,
    showQuickslotWheel = true, showActiveQuickslot = true, allowQuickslotDrag = true, lockQuickslotAssignments = false,
    highlightSelectedQuickslot = true, showEmptyQuickslotHint = true, quickslotLowCountWarning = 0,
    quickslotCounterPriority = "cooldown",
    quickslotPickerCategory = "all", lastQuickslotFilter = "all", focusQuickslotSearch = false,
    quickslotPickerScale = 100, quickslotPickerSort = "ascending", rememberQuickslotSearch = false, keepQuickslotPickerOpen = false,
    showPlayerShield = true, showXP = true, showMountStamina = true, showGroupShield = true,
    showPermanentBuffs = true, showBuffTimers = true, showBuffStacks = true,
    showPlayerBeneficialBuffs = true, showPlayerDebuffs = true, showLongPlayerBuffs = true,
    showMundusBuffs = true, showESOPlusBuff = true, showRecallBuff = true, showArtificialPlayerEffects = true,
    playerBuffOrder = "priority", playerBuffColumns = 12, playerBuffRows = 2, playerBuffAlignment = "center",
    showPlayerBuffOverflow = true, playerBuffTimeFormat = "compact", playerBuffExpiryWarning = 0,
    showGroupPermanentBuffs = true, showGroupBuffTimers = true, showGroupBuffStacks = true, groupBuffTooltips = true,
    showBuffDescriptions = true, showBuffTooltipTiming = true, showBuffTooltipSource = true,
    showSkillHotkeys = true, showSkillDurations = false, showSkillDurationBars = true,
    showBackBarHotkeys = true,
    skillDurationBarWidth = 5,
    skillExpiryPulseSeconds = 0.5,
    showSkillExpiryAlerts = false, skillExpiryAlertScope = "both",
    skillExpiryAlertSize = 200, skillExpiryAlertSeconds = 2.5, skillExpiryAlertLimit = 6,
    skillExpiryAlertPosition = "hud", showSkillAlertHotkey = true, showSkillAlertElapsed = true,
    animateSkillTiles = true, skillActiveIconScale = 80, skillExpiryIconScale = 150,
    skillDurationWarningSeconds = 0, skillTimerTenths = false, showGlobalSkillCooldown = false,
    keepTimedBackBarBright = true,
    skillDurationBarColor = {r = 0.0431372561, g = 1, b = 0},
    showSkillCooldowns = false, backBarOpacity = 58,
    showQuickslotHotkeys = true, showQuickslotCount = true, showQuickslotCooldowns = true,
    buffTooltips = true, skillTooltips = true, quickslotTooltips = true, showBuffAbilityIds = false,
    attributeMax = false, attributePercent = false, groupMax = false, groupPercent = true,
    healthSectionWidth = 100,
    showPerformanceMonitor = true, performanceMonitorExpanded = false, performanceCombatVisibility = "always",
    performanceShowFps = true, performanceShowPing = true, performanceShowHistory = true, performanceExpandInGeurtsy = true,
    performanceWarnFps = 0, performanceWarnPing = 0, hideDefaultPerformanceMeter = true,
    performanceShowGraph = true, performanceShowPeakPing = true, performanceHistorySeconds = 30,
    performanceGraphMetric = "frame", performanceFrameCeiling = 50, performanceLatencyCeiling = 300,
    performanceReferenceFps = 60, performanceShowGuide = true, performanceShowPingUnits = true,
    performanceShowHistoryButton = true, performanceUpdateMs = 300,
    showIndicators = true, showUpkeepFood = true, showUpkeepGear = true, showUpkeepBackpack = true, showUpkeepBank = true,
    showTargetInfo = true, targetInfoFilter = "all", targetInfoCombatVisibility = "always",
    targetRememberLast = true, targetMemorySeconds = 0, targetShowEmpty = true, hideDefaultTargetFrame = true,
    targetHealthReadout = "both", targetShowHealthBar = true, targetShowShield = true, targetUseReactionHealthColor = true,
    targetShowLevel = true, targetShowMarker = true, targetShowReaction = true, targetShowDifficulty = true,
    targetShowIdentity = true, targetShowTitle = true, targetShowTargetsTarget = true,
    targetShowDebuffs = true, targetDebuffSource = "all", targetDebuffTimers = true, targetDebuffStacks = true,
    targetDebuffTooltips = true, targetDebuffLimit = 9, targetDebuffOverflow = true,
    targetWidthPercent = 100, targetCombatGrowth = 20,
    showFoodCountdown = true, foodExpiryWarningMinutes = 0, warnMissingFood = true, upkeepFoodTimerFormat = "clock",
    repairWarningPercent = 20, upkeepGearFormat = "theme",
    lowBagSpaceWarning = 0, lowBankSpaceWarning = 0, upkeepCapacityFormat = "used", showUpkeepDividers = true,
    showQuestTracker = true, hideStockQuestTracker = true, unlockQuestTracker = true,
    questTrackerScale = 100, questTrackerView = "all", questTrackerSort = "journal", questTrackerPageLimit = 0,
    showQuestLocation = true, showQuestObjectives = true, showQuestHoverDetails = true, hideEmptyQuestTracker = false,
    showQuestObjectiveProgress = true, questObjectiveLines = 2,
    showQuestTrackButton = true, showQuestPinsButton = true, showQuestDetailsButton = true,
    showQuestAbandonButton = true, showQuestTravelButton = true, showQuestMarkerFilterButton = true, showQuestViewButton = true,
    questTrackerPosition = {x = 2601.1875, y = 912.572265625},
    questTrackerDimensions = {width = 391.7812001483, height = 745.734375},
    hideUnfinishedQuests = false, questMarkerOverrides = {},
    trackedQuestMarkerColor = {r = 0.25, g = 1, b = 0.42},
    untrackedQuestMarkerColor = {r = 1, g = 0.84, b = 0.20},
    unfinishedQuestMarkerColor = {r = 1, g = 0.27, b = 0.24},
    showInventoryShortcuts = true, showReloadButton = true,
    showEatShortcut = true, showDrinkShortcut = true, showRepairShortcut = true,
    showMatrixChat = true, showMatrixChatFont = true,
    chatSidePadding = 10, chatTopPadding = 12, chatBottomPadding = 10,
    chatOpacity = 91, chatFadeAmount = 20,
    showCombatChatCards = true, combatChatReadSeconds = 5, combatChatFontSize = 14, combatChatOpacity = 100,
    combatChatShowWhileMinimized = true, combatChatMaxCards = 8, combatChatMaxLines = 0,
    combatChatWidthPercent = 100, combatChatHeightPercent = 100, combatChatUseHudGap = true, combatChatGap = 8,
    combatChatFadeInMs = 180, combatChatFadeOutMs = 450,
    scale = 115, playerWidth = 150, playerHeight = 121, groupWidth = 150, groupHeight = 125, opacity = 100,
    playerBottom = 10, groupLeft = 21.65625, groupTop = 209.9375,
    playerSectionGap = 12, panelScales = {
        attributes = 1,
        chat = 0.7882489844,
        compass = 1,
        loot = 1.0907210141,
        quickslots = 1,
        upkeep = 1.5126275548,
    },
    indicatorPosition = {x = 1239.34375, y = 115},
    playerSectionOrder = "quickslotsFirst",
    buffsOffsetX = -6.1141304515, buffsOffsetY = -9.2638340175, attributesOffsetX = 0, attributesOffsetY = 0,
    quickslotsOffsetX = 0, quickslotsOffsetY = 0, abilitiesOffsetX = 0, abilitiesOffsetY = 0,
    companionOffsetX = 0, companionOffsetY = 0,
}

local settings, root, playerWindow, groupWindow
local groupPreviewWindow, groupPreview
local skillPreviewWindow, skillPreview
local playerAlertPreviewWindow, playerAlertPreview
local playerName, groupHeading, resources, playerBuffs, skillBars, skillPanel, quickslots, indicators
local groupRows = {}
local alertResize = {
    duration = 0.28, resourceDuration = 0.22, damageFlashDuration = 0.18,
    updateName = ADDON .. "AlertResize", running = false,
}
local activePalette = THEMES.woodland
local themedControls, themedBackdrops = {}, {}
local nativePanels = { controls = {}, unitFrames = {} }
local controlLayout = {}
local playerLayout = {
    trace = GeurtsESOBeastLog.For("HUD", "HUD"),
    editor = hud.modeLayout,
    widthRatio = 1, controls = {},
    attributeHeightScale = 0.75,
    interaction = hud.interactionPanel,
    lootLog = hud.lootLog,
    panels = hud.panelLayout,
    mode = {progress = 0, target = 0, updateName = ADDON .. "GeurtsyMode"},
    transition = {updateName = ADDON .. "ResumeAfterLoading", settleMs = 600},
    hotkeys = {
        {id = "SETTINGS", name = "Open ESO Beast settings", tooltip = "Assign a key to open the themed settings menu."},
        {id = "TOGGLE_MODE", name = "Toggle Geurtsy Mode", key = "geurtsyMode",
            tooltip = "Assign a key to switch between the regular HUD and Geurtsy Mode."},
        {id = "FREELOOK_FOV", name = "FreeLook and zoom (Alt)", action = "GAME_CAMERA_MOUSE_FREE_LOOK",
            tooltip = "Assign ESO's Free Look key. Holding it also zooms the third-person camera in Geurtsy Mode."},
        {id = "LOCK_LAYOUT", name = "Toggle HUD layout lock", key = "lockHudLayout",
            tooltip = "Assign a key to lock or unlock moving and resizing the regular HUD panels."},
        {id = "LOOT_LOG", name = "Toggle Loot Log", key = "showLootLog",
            tooltip = "Assign a key to show or hide the reward history without changing recording preferences."},
        {id = "QUEST_TRACKER", name = "Toggle Quest Tracker", key = "showQuestTracker",
            tooltip = "Assign a key to show or hide the custom Quest Tracker."},
        {id = "UPKEEP", name = "Toggle Upkeep panel", key = "showIndicators",
            tooltip = "Assign a key to show or hide the Upkeep panel."},
        {id = "MINIMAP", name = "Toggle minimap and world guides",
            tooltip = "Assign a key to turn the minimap and its world guides on or off. Requires the separate Minimap add-on."},
    },
    sections = {
        buffs = { name = "Buffs and character name", x = "buffsOffsetX", y = "buffsOffsetY" },
        attributes = { name = "Resources", x = "attributesOffsetX", y = "attributesOffsetY" },
        quickslots = { name = "Quickslots", x = "quickslotsOffsetX", y = "quickslotsOffsetY" },
        abilities = { name = "Abilities", x = "abilitiesOffsetX", y = "abilitiesOffsetY" },
    },
}
local groupLayout = {
    widthRatio = 1, controls = {}, size = 0, members = {},
    explorationHeight = 178, combatHeight = 68, buffSize = 23,
    commandInset = 12,
    combatMetersTop = 29, combatMetersHeight = 32, companionMeterFadeStart = 0.6,
    roleOrder = { [LFG_ROLE_TANK] = 1, [LFG_ROLE_HEAL] = 2, [LFG_ROLE_DPS] = 3 },
    minimumHeight = GROUP_HEADING_HEIGHT + GROUP_ROWS_PER_COLUMN * (GROUP_CARD_HEIGHT + GROUP_ROW_GAP),
}
local squareContentsLayout = { widthRatio = 1, controls = {} }
local matrix = {
    font = "GeurtsWoodlandHUD/IBMPlexMono-Medium.slug|%d|soft-shadow-thin",
    panelTexture = "/" .. ADDON .. "/MatrixPanel.dds",
    fonts = {}, captions = {}, decorations = {}, resourceTitles = {},
    frames = {},
    compass = {
        active = false, originalAlpha = {}, modePosition = {point = TOP, x = 0, y = 0},
        halfSpan = 54, step = 5, headingWidth = 100, tickLabelWidth = 34,
        directions = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"},
    },
    resourcePaddingX = 18, resourcePaddingY = 8,
    skillPaddingX = 18, skillPaddingY = 12,
    panelPulseScale = 1.045,
}
local sceneShowing, activeCharacter, ticking = false, false, false
local nextDetailRefresh = 0
local hoveredSlot, openTooltip

function playerLayout:ShowsForCombat(mode)
    if mode == "combat" then return self.inCombat == true end
    if mode == "peace" then return not self.inCombat end
    return true
end

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function alertResize.Ease(progress)
    return progress * progress * (3 - 2 * progress)
end

function playerLayout:IsMode()
    return not not (settings and settings.enabled and settings.geurtsyMode)
end

function playerLayout:AnchorPanelAt(control, parent, position, layout)
    if position then
        local anchorPoint = position.point or TOPLEFT
        local parentPoint = position.relativePoint or anchorPoint
        local anchored, point, relativeTo, relativePoint, x, y = control:GetAnchor(0)
        if anchored and point == anchorPoint and relativeTo == parent and relativePoint == parentPoint
            and math.abs(x - position.x) < 0.01 and math.abs(y - position.y) < 0.01
            and control:GetNumAnchors() == 1 then return end
        if layout and not layout.originalAnchors then
            layout.originalAnchors = {}
            for index = 0, control:GetNumAnchors() - 1 do
                local anchor = {control:GetAnchor(index)}
                if anchor[1] then table.insert(layout.originalAnchors, anchor) end
            end
        end
        control:ClearAnchors()
        control:SetAnchor(anchorPoint, parent, parentPoint, position.x, position.y)
    elseif layout and layout.originalAnchors then
        control:ClearAnchors()
        for _, anchor in ipairs(layout.originalAnchors) do control:SetAnchor(unpack(anchor, 2, 7)) end
        layout.originalAnchors = nil
    end
end

function playerLayout:AbilitiesVisible()
    return self:IsMode() or settings.showSkills and self:ShowsForCombat(settings.skillCombatVisibility)
end

function playerLayout:PanelHidden(key)
    return self:IsMode() and self.editor:IsHidden(key, self.mode.target == 1)
end

function playerLayout:BuffsVisible()
    return (settings.showPlayerBeneficialBuffs or settings.showPlayerDebuffs or settings.showRecallBuff)
        and (self:IsMode() or settings.showBuffs and self:ShowsForCombat(settings.buffsCombatVisibility))
end

function playerLayout:UpkeepVisible()
    return settings.enabled and settings.showIndicators and indicatorLayout.HasContent()
        and (self:IsMode() or self:ShowsForCombat(settings.upkeepCombatVisibility))
end

function playerLayout.mode.Mix(from, to, progress)
    return from + (to - from) * progress
end

local function NumberText(value)
    return ZO_CommaDelimitDecimalNumber(math.floor((value or 0) + 0.5))
end

local function PercentText(ratio)
    return string.format("%d%%", math.floor(ratio * 100 + 0.5))
end

local function Ratio(current, maximum)
    return maximum and maximum > 0 and Clamp((current or 0) / maximum, 0, 1) or 0
end

local function HealthSectionWidth()
    return RESOURCE_HEALTH_WIDTH * settings.healthSectionWidth / 100
end

local function ResourceLayoutWidth(healthWidth)
    return 2 * (RESOURCE_SIDE_WIDTH + RESOURCE_GAP) + healthWidth
end

local function HealthColor(ratio)
    local from, to, fraction = COLORS.red, COLORS.yellow, Clamp((ratio - 0.25) / 0.30, 0, 1)
    if ratio > 0.55 then
        from, to, fraction = COLORS.yellow, COLORS.green, Clamp((ratio - 0.55) / 0.30, 0, 1)
    end
    from, to = activePalette[from] or from, activePalette[to] or to
    return from[1] + (to[1] - from[1]) * fraction,
        from[2] + (to[2] - from[2]) * fraction,
        from[3] + (to[3] - from[3]) * fraction, 1
end

local function ThemeColor(color)
    return activePalette[color] or color
end

local function SetThemedColor(control, color)
    themedControls[control] = color
    control:SetColor(unpack(ThemeColor(color)))
end

local function ApplyTheme()
    local palette = THEMES[settings.hudTheme] or THEMES.woodland
    if palette == activePalette then return end
    activePalette = palette
    for control, color in pairs(themedControls) do
        control:SetColor(unpack(ThemeColor(color)))
    end
    for backdrop, colors in pairs(themedBackdrops) do
        matrix.PaintPanel(backdrop, ThemeColor(colors.center), ThemeColor(colors.edge))
    end
    matrix.Apply()
    hud.deathRecap:ApplyTheme()
end

local function AnchorControl(control, point, parent, x, y)
    local bounds = controlLayout[control]
    if bounds then
        bounds.point, bounds.x, bounds.y = point, x, y
        x = x * bounds.layout.widthRatio
    end
    control:ClearAnchors()
    control:SetAnchor(point, parent, point, x, y)
end

local function SetFontForWidth(label, font, size, widthRatio)
    local scaledSize = math.floor(size * math.min(1, widthRatio) + 0.5)
    if activePalette == THEMES.matrix and matrix.fonts[label] then font = matrix.font end
    label:SetFont(string.format(font, scaledSize))
    return scaledSize
end

local function ResizeControlWidth(control, bounds)
    local widthRatio = bounds.layout.widthRatio
    if bounds.square then
        control:SetDimensions(bounds.width, bounds.width)
        control:SetScale(math.min(1, widthRatio) * (bounds.motionScale or 1))
        AnchorControl(control, CENTER, bounds.parent, 0, 0)
    else
        control:SetWidth(bounds.width * widthRatio)
        AnchorControl(control, bounds.point, bounds.parent, bounds.x, bounds.y)
        if bounds.font then SetFontForWidth(control, bounds.font, bounds.fontSize, widthRatio) end
    end
end

local function SetLayoutWidth(control, width)
    local bounds = controlLayout[control]
    bounds.width = width
    ResizeControlWidth(control, bounds)
end

local function SetLayoutX(control, x)
    local bounds = controlLayout[control]
    AnchorControl(control, bounds.point, bounds.parent, x, bounds.y)
end

local function Control(parent, kind, width, height, x, y)
    local control = WM:CreateControl(nil, parent, kind)
    local parentBounds = controlLayout[parent]
    -- Children of a square tile inherit its uniform scale and use their base dimensions.
    local layout = (parent == playerWindow or parent == skillPreviewWindow or parent == playerAlertPreviewWindow) and playerLayout or
        (parent == groupWindow or parent == groupPreviewWindow) and groupLayout or
        parentBounds and (parentBounds.square and squareContentsLayout or parentBounds.layout)
    if layout then
        local bounds = { parent = parent, width = width, layout = layout }
        controlLayout[control] = bounds
        layout.controls[control] = bounds
        width = width * layout.widthRatio
    end
    control:SetDimensions(width, height)
    AnchorControl(control, TOPLEFT, parent, x, y)
    return control
end

local function Backdrop(parent, width, height, x, y, color, border)
    local backdrop = Control(parent, CT_BACKDROP, width, height, x, y)
    backdrop:SetEdgeTexture("", 8, 2, 2, 0)
    backdrop:SetInsets(1, 1, 1, 1)
    themedBackdrops[backdrop] = { center = color, edge = border }
    backdrop:SetCenterColor(unpack(ThemeColor(color)))
    backdrop:SetEdgeColor(unpack(ThemeColor(border)))
    backdrop:SetDrawLayer(DL_BACKGROUND)
    return backdrop
end

local function Label(parent, width, height, x, y, size, color, align, bold, terminal)
    local label = Control(parent, CT_LABEL, width, height, x, y)
    local font = bold and BOLD or FONT
    if terminal then matrix.fonts[label] = { font = font, size = size } end
    local bounds = controlLayout[label]
    if bounds then bounds.font, bounds.fontSize = font, size end
    SetFontForWidth(label, font, size, bounds and bounds.layout.widthRatio or 1)
    SetThemedColor(label, color)
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return label
end

function matrix.SetLabelSize(label, size)
    local style = matrix.fonts[label]
    style.size = size
    SetFontForWidth(label, style.font, size, 1)
end

function matrix.Caption(label, text, shortText)
    matrix.captions[label] = { text, shortText or text:upper() }
    label:SetText(activePalette == THEMES.matrix and matrix.captions[label][2] or text)
end

function matrix.Solid(parent, layer, red, green, blue, alpha)
    local rectangle = WM:CreateControl(nil, parent, CT_BACKDROP)
    rectangle:SetCenterColor(red, green, blue, alpha)
    rectangle:SetEdgeColor(0, 0, 0, 0)
    rectangle:SetDrawLayer(layer)
    return rectangle
end

function matrix.Decoration(control)
    matrix.decorations[#matrix.decorations + 1] = control
    control:SetHidden(activePalette ~= THEMES.matrix)
    return control
end

function matrix.Corners(panel, inset)
    local strokes = inset and {
        {2.5, 0, 6, 1.5}, {1, 1, 1.5, 1.5}, {0, 2.5, 1.5, 6},
    } or {{0, 0, 7, 1}, {0, 0, 1, 7}}
    inset = inset or 0
    for _, point in ipairs({TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT}) do
        local horizontal = (point == TOPRIGHT or point == BOTTOMRIGHT) and -1 or 1
        local vertical = (point == BOTTOMLEFT or point == BOTTOMRIGHT) and -1 or 1
        for _, stroke in ipairs(strokes) do
            local x, y, width, height = unpack(stroke)
            local accent = matrix.Decoration(matrix.Solid(panel, DL_CONTROLS, 0.44, 0.96, 0.60, 0.9))
            accent:SetDimensions(width, height)
            accent:SetAnchor(point, panel, point, horizontal * (inset + x), vertical * (inset + y))
        end
    end
end

function matrix.PaintPanel(panel, center, edge)
    local frame = matrix.frames[panel]
    if not frame or (activePalette ~= THEMES.matrix and not frame.fillGradient) then
        panel:SetCenterColor(unpack(center))
        panel:SetEdgeColor(unpack(edge))
        return
    end
    panel:SetCenterColor(0, 0, 0, 0)
    panel:SetEdgeColor(0, 0, 0, 0)
    local accent = frame.fillGradient and skillMotion.BlendColor(center, edge, frame.fillGradient)
    if accent then accent[4] = center[4] end
    for index, tile in ipairs(frame.fill) do
        local column = (index - 1) % 3
        if accent and column == 1 then
            tile:SetGradientColors(ORIENTATION_HORIZONTAL, accent[1], accent[2], accent[3], accent[4],
                center[1], center[2], center[3], center[4])
        else
            tile:SetColor(unpack(accent and column == 0 and accent or center))
        end
    end
    for _, tile in ipairs(frame.edge) do tile:SetColor(edge[1], edge[2], edge[3], edge[4] * 0.76) end
end

function matrix.RoundPanel(panel, radius, bracketInset, fillGradient)
    -- The atlas has separate fill and outline masks with fixed-size corner slices.
    radius = radius or 8
    local points = {
        {TOPLEFT, TOPLEFT, TOPRIGHT, TOPRIGHT},
        {TOPLEFT, TOPLEFT, TOPRIGHT, TOPRIGHT},
        {BOTTOMLEFT, BOTTOMLEFT, BOTTOMRIGHT, BOTTOMRIGHT},
        {BOTTOMLEFT, BOTTOMLEFT, BOTTOMRIGHT, BOTTOMRIGHT},
    }
    local offsets, pixels = {0, radius, -radius, 0}, {8, 24, 40, 56}
    local frame = { fill = {}, edge = {}, fillGradient = fillGradient }
    matrix.frames[panel] = frame
    for _, layer in ipairs({{tiles = frame.fill, shift = 0}, {tiles = frame.edge, shift = 64}}) do
        for y = 1, 3 do
            for x = 1, 3 do
                if layer.shift == 0 or x ~= 2 or y ~= 2 then
                    local tile = WM:CreateControl(nil, panel, CT_TEXTURE)
                    if not fillGradient then matrix.Decoration(tile) end
                    tile:SetTexture(matrix.panelTexture)
                    tile:SetTextureCoords((pixels[x] + layer.shift) / 128, (pixels[x + 1] + layer.shift) / 128,
                        pixels[y] / 64, pixels[y + 1] / 64)
                    tile:SetAnchor(TOPLEFT, panel, points[y][x], offsets[x], offsets[y])
                    tile:SetAnchor(BOTTOMRIGHT, panel, points[y + 1][x + 1], offsets[x + 1], offsets[y + 1])
                    tile:SetDrawLayer(DL_BACKGROUND)
                    tile:SetDrawLevel(layer.shift == 0 and 0 or 1)
                    tile:SetMouseEnabled(false)
                    layer.tiles[#layer.tiles + 1] = tile
                end
            end
        end
    end
    if bracketInset ~= false then matrix.Corners(panel, bracketInset or 6) end
    local colors = themedBackdrops[panel]
    matrix.PaintPanel(panel, ThemeColor(colors.center), ThemeColor(colors.edge))
end

function matrix.SampleWhite(texture)
    texture:SetTexture(matrix.panelTexture)
    texture:SetTextureCoords(0.20, 0.30, 0.40, 0.60)
end

function matrix.CreateButtonBackdrop(button, width, height, style)
    local backdrop = Backdrop(button, width, height, 0, 0, COLORS.panel, style and style.border or COLORS.border)
    if style and style.rounded then
        matrix.RoundPanel(backdrop, 4, false)
    else
        local bevel = hud.settingsMenu.BevelButton(button, ADDON, true)
        SetThemedColor(bevel, COLORS.bevel)
    end
    if style and style.stretch then
        backdrop:ClearAnchors()
        backdrop:SetAnchorFill(button)
    end
    return backdrop
end

function matrix.VisibleChatFrame()
    local chatBox = hud.chatBox
    if chatBox.active then return chatBox.control end
    if not ZO_ChatSystem_ShouldUseKeyboardChatSystem() then return end
    local system = KEYBOARD_CHAT_SYSTEM
    local container = system and system.primaryContainer
    if container and not system:IsMinimized()
        and (not container.control:IsControlHidden() or hud.combatChat:IsHiding(system)) then
        return container.control
    end
end

function matrix.UpdateCombatChat()
    local mode, system = playerLayout.mode, KEYBOARD_CHAT_SYSTEM
    local combatChat, chatBox = hud.combatChat, hud.chatBox
    local combat = ticking and not playerLayout.editor.active and settings.showCombatChatCards and playerLayout:IsMode()
        and not playerLayout:PanelHidden("chat") and (mode.target == 1 or mode.progress > 0)
    local receiving = combat and mode.target == 1
    local alpha = settings.opacity / 100 * (receiving and 1 or mode.progress)
    local gap = playerLayout.panels:PanelGap()
    if chatBox.active then
        combatChat:SetStandaloneFrame(combat and chatBox.control or nil, receiving, alpha, gap)
        chatBox:SetCombat(combat, combatChat.receiveStandalone, combatChat.clearStandalone)
    else
        chatBox:SetCombat(false)
        local container = system and system.primaryContainer
        if combat and container and ZO_ChatSystem_ShouldUseKeyboardChatSystem() then
            local insetX, insetY = playerLayout.HudEdgeInset()
            combatChat:SetState(system, container.control, receiving, alpha, gap, insetX, insetY)
        else
            combatChat:SetState(nil)
        end
    end
end

function matrix.UpdateChatFrame()
    local system = KEYBOARD_CHAT_SYSTEM
    local visible = ticking and (playerLayout:IsMode() or settings.showMatrixChat and activePalette == THEMES.matrix)
        and ZO_ChatSystem_ShouldUseKeyboardChatSystem() and system and system.primaryContainer ~= nil
    local mode = playerLayout:IsMode()
    playerLayout.trace.Sample("matrix-chat", "visible", not not visible)
    hud.chatBox:SetEnabled(not not visible, system, mode)

    local native = ticking and mode and not visible and matrix.VisibleChatFrame() or nil
    local dock = matrix.nativeChatDock
    if dock and dock.control ~= native then
        playerLayout:AnchorPanelAt(dock.control, root, nil, dock)
        matrix.nativeChatDock, dock = nil, nil
    end
    if native then
        dock = dock or {control = native}
        matrix.nativeChatDock = dock
        local x, y = playerLayout.HudEdgeInset()
        playerLayout:AnchorPanelAt(native, root, {point = BOTTOMLEFT, x = x, y = -y}, dock)
    end
end

function playerLayout:AttributePadding()
    if activePalette == THEMES.matrix then
        return matrix.resourcePaddingX, matrix.resourcePaddingY * self.attributeHeightScale
    end
    return 6, 2 * self.attributeHeightScale
end

function matrix.Apply()
    local isMatrix = activePalette == THEMES.matrix
    for label, style in pairs(matrix.fonts) do
        local bounds = controlLayout[label]
        SetFontForWidth(label, style.font, style.size, bounds and bounds.layout.widthRatio or 1)
    end
    for label, captions in pairs(matrix.captions) do label:SetText(captions[isMatrix and 2 or 1]) end
    for label, color in pairs(matrix.resourceTitles) do
        label:SetColor(unpack(ThemeColor(isMatrix and color or COLORS.text)))
    end
    for _, decoration in ipairs(matrix.decorations) do decoration:SetHidden(not isMatrix) end
    if groupLayout.companion then matrix.PositionCompanion(groupLayout.companion) end
end

function matrix.AddButtonHover(control, canHighlight)
    local handler = "GeurtsHudButtonHover"
    local hoverAlpha = 0.24
    local isButton = control:GetType() == CT_BUTTON
    local highlight, animation, lit

    local function ClearHighlight()
        lit = false
        if not animation then return end
        animation:Stop()
        highlight:SetAlpha(0)
    end

    local function RefreshHighlight()
        local state = isButton and control:GetState()
        local enabled = state ~= BSTATE_DISABLED and state ~= BSTATE_DISABLED_PRESSED
            and (not canHighlight or canHighlight())
        if enabled == lit then return end
        if not enabled then
            ClearHighlight()
            return
        end
        if not highlight then
            highlight = matrix.Solid(control, DL_CONTROLS, 1, 1, 1, 1)
            highlight:SetAnchor(TOPLEFT, control, TOPLEFT, 2, 2)
            highlight:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -2, -2)
            highlight:SetDrawLevel(2)
            highlight:SetMouseEnabled(false)
            highlight:SetInheritAlpha(true)
            highlight:SetAlpha(0)
            animation = ZO_AlphaAnimation:New(highlight)
            animation:SetMinMaxAlpha(0, hoverAlpha)
        end
        highlight:SetCenterColor(unpack(ThemeColor(COLORS.gold)))
        lit = true
        animation:FadeIn(0, 90)
    end

    control:SetHandler("OnMouseEnter", function()
        RefreshHighlight()
        if isButton or canHighlight then
            -- A button can become unavailable while the cursor is still on it.
            control:SetHandler("OnUpdate", RefreshHighlight, handler)
        end
    end, handler)
    control:SetHandler("OnMouseExit", function()
        control:SetHandler("OnUpdate", nil, handler)
        lit = false
        if highlight and highlight:GetAlpha() > 0 then
            animation:FadeOut(0, 140 / hoverAlpha)
        else
            ClearHighlight()
        end
    end, handler)
    control:SetHandler("OnEffectivelyHidden", function()
        control:SetHandler("OnUpdate", nil, handler)
        ClearHighlight()
    end, handler)
end

local function CreateHudButton(parent, width, height, x, y, onClick, style)
    local button = Control(parent, CT_BUTTON, width, height, x, y)
    button:SetMouseEnabled(true)
    button:SetClickSound(HUD_CLICK_SOUND)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
    matrix.CreateButtonBackdrop(button, width, height, style)
    if not (style and style.customHover) then matrix.AddButtonHover(button) end
    local fontSize = style and style.fontSize or 11
    local label = Label(button, width, height, 0, 0, fontSize, style and style.text or COLORS.text, TEXT_ALIGN_CENTER, true, true)
    if style and style.stretch then
        label:ClearAnchors()
        label:SetAnchorFill(button)
    end
    label:SetDrawLayer(DL_TEXT)
    label:SetMouseEnabled(false)
    button:SetHandler("OnClicked", function(control, mouseButton)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not control:IsControlHidden() then onClick() end
    end)
    return button, label
end

function cursorHotkey:Anchor()
    local panel, position = self.control, settings.cursorKeyPosition
    panel:SetScale(playerLayout.panels:Scale("cursor") * playerLayout.panels:ModeScale())
    panel:ClearAnchors()
    if position then
        panel:SetAnchor(TOPLEFT, root, TOPLEFT, position.x, position.y)
    else
        panel:SetAnchor(BOTTOM, self.anchor, TOP, 0, -playerLayout.panels:PanelGap())
    end
end

function cursorHotkey:Initialize(parent, anchor, onHide)
    local expandedWidth, rowHeight = 264, 34
    local hideWidth, bindWidth, buttonGap = 52, 62, 6
    local panel = Control(parent, CT_CONTROL, expandedWidth, rowHeight, 0, 0)
    panel:SetClampedToScreen(true)
    panel:SetHidden(true)
    self.control, self.anchor = panel, anchor
    self:Anchor()

    local background = Backdrop(panel, expandedWidth, rowHeight, 0, 0, COLORS.panel, COLORS.border)
    background:ClearAnchors()
    background:SetAnchorFill(panel)
    matrix.RoundPanel(background)

    local title = Label(panel, 78, rowHeight, 10, 0, 12, COLORS.gold, nil, true, true)
    title:SetText("Cursor Key")
    local hotkey = Label(panel, 1, rowHeight, 91, 0, 13, COLORS.text, nil, true, true)
    local hint = Label(panel, expandedWidth - 20, 34, 10, rowHeight - 1, 12, COLORS.text)
    local hide, hideLabel = CreateHudButton(panel, hideWidth, 26, 0, 0, onHide, {rounded = true})
    AnchorControl(hide, TOPRIGHT, panel, -8, 4)
    hideLabel:SetText("Hide")
    local bind, bindLabel = CreateHudButton(panel, bindWidth, 26, 0, 0, function()
        local layer, category, action = GetActionIndicesFromName(self.action)
        if not layer then return end
        hud.chatBox:FinishRename(false)
        if KEYBOARD_CHAT_SYSTEM and KEYBOARD_CHAT_SYSTEM:IsTextEntryOpen() then
            KEYBOARD_CHAT_SYSTEM:CloseTextEntry(true)
        end
        ZO_Dialogs_ShowDialog("BINDINGS", {
            layerIndex = layer, categoryIndex = category, actionIndex = action, bindingIndex = 1,
            localizedActionName = GetString(_G["SI_BINDING_NAME_" .. self.action]),
        })
    end, { rounded = true })
    bindLabel:SetText("Bind")

    local function RefreshBinding()
        local binding = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(
            self.action, KEYBIND_TEXT_OPTIONS_FULL_NAME)
        local isBound = binding ~= nil and binding ~= ""
        local showHint = not isBound and settings.showCursorSetupHint
        local showHide = settings.showCursorHideButton
        local showBind = not isBound or settings.showCursorBindWhenBound
        hide:SetHidden(not showHide)
        bind:SetHidden(not showBind)
        AnchorControl(bind, TOPRIGHT, panel, showHide and -(8 + hideWidth + buttonGap) or -8, 4)
        hotkey:SetHidden(not isBound)
        hint:SetHidden(not showHint)
        local buttonWidth = (showHide and hideWidth + buttonGap or 0) + (showBind and bindWidth + buttonGap or 0)
        if isBound then
            local width = math.ceil(hotkey:GetStringWidth(binding)) + 4
            hotkey:SetWidth(width)
            hotkey:SetText(binding)
            panel:SetDimensions(math.max(158, 101 + buttonWidth + width), rowHeight)
        elseif showHint then
            local chatKey = ZO_Keybindings_GetHighestPriorityBindingStringFromAction("START_CHAT_ENTER")
            if chatKey and chatKey ~= "" and GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_RETURN_CURSOR_ON_CHAT_FOCUS) then
                hint:SetText("Press " .. chatKey .. " to free the cursor,\nthen click Bind.")
            else
                hint:SetText("To bind without a cursor,\nopen Esc > Controls.")
            end
            panel:SetDimensions(expandedWidth, rowHeight + 36)
        else
            panel:SetDimensions(math.max(108, 101 + buttonWidth), rowHeight)
        end
    end
    self.RefreshBinding = RefreshBinding
    for _, callback in ipairs({"OnKeybindingSet", "OnKeybindingCleared", "OnKeybindingsLoaded", "OnInputLanguageChanged"}) do
        KEYBINDINGS_MANAGER:RegisterCallback(callback, RefreshBinding)
    end
    panel:SetHandler("OnEffectivelyShown", RefreshBinding)
    RefreshBinding()
end

local function SetCapsuleWidth(capsule, width)
    local capWidth = math.min(capsule.height / 2, width / 2)
    local middleWidth = width - 2 * capWidth
    capsule.control:SetWidth(width)
    capsule.left:SetWidth(capWidth)
    capsule.middle:SetHidden(middleWidth <= 0)
    capsule.middle:SetWidth(math.max(1, middleWidth))
    capsule.right:SetWidth(capWidth)
end

local function CreateCapsule(parent, width, height, x, y, fill)
    local container = Control(parent, CT_CONTROL, width, height, x, y)
    local top, bottom = 0, 0.25
    if fill then top, bottom = 0.5, 0.75 end

    local function Slice(left, right, anchor, anchorX)
        local texture = WM:CreateControl(nil, container, CT_TEXTURE)
        texture:SetDimensions(height / 2, height)
        texture:SetAnchor(anchor, container, anchor, anchorX, 0)
        texture:SetTexture(ATTRIBUTE_TEXTURE)
        texture:SetTextureCoords(left, right, top, bottom)
        texture:SetDrawLayer(fill and DL_CONTROLS or DL_BACKGROUND)
        if not fill then SetThemedColor(texture, COLORS.meterTrack) end
        return texture
    end

    -- The center stretches to the meter width while the caps retain their curve.
    local capsule = {
        control = container, height = height,
        left = Slice(0, 0.25, TOPLEFT, 0),
        middle = Slice(0.25, 0.75, TOPLEFT, height / 2),
        right = Slice(0.75, 1, TOPRIGHT, 0),
    }
    local bounds = controlLayout[container]
    SetCapsuleWidth(capsule, width * (bounds and bounds.layout.widthRatio or 1))
    return capsule
end

local function CreateMeter(parent, width, height, x, y, matrixStyle, matrixHeight, gradientAllThemes)
    local frame = CreateCapsule(parent, width, height, x, y)
    local fill = CreateCapsule(frame.control, width - 2, height - 2, 1, 1, true)
    fill.track = frame
    fill.maxWidth = width - 2
    local bounds = controlLayout[fill.control]
    fill.widthRatio = bounds and bounds.layout.widthRatio or 1
    if matrixStyle or gradientAllThemes then
        local flat = { gradient = gradientAllThemes or matrixStyle == "gradient", allThemes = gradientAllThemes }
        flat.track = matrix.Solid(frame.control, DL_BACKGROUND, 0.09, 0.20, 0.14, 1)
        flat.track:SetHeight(matrixHeight or height)
        flat.track:SetAnchor(TOPLEFT, frame.control, TOPLEFT, 0, 0)
        flat.track:SetAnchor(TOPRIGHT, frame.control, TOPRIGHT, 0, 0)
        flat.fill = WM:CreateControl(nil, flat.track, CT_TEXTURE)
        matrix.SampleWhite(flat.fill)
        flat.fill:SetDrawLayer(DL_CONTROLS)
        flat.fill:SetAnchor(TOPLEFT, flat.track, TOPLEFT, 1, 1)
        flat.fill:SetHeight((matrixHeight or height) - 2)
        flat.track:SetHidden(true)
        fill.flat = flat
    end
    return fill
end

local function SetMeter(meter, ratio, red, green, blue, alpha)
    meter.fillRatio = ratio
    local bounds = controlLayout[meter.control]
    local widthRatio = bounds and bounds.layout.widthRatio or 1
    if widthRatio ~= meter.widthRatio then
        SetCapsuleWidth(meter.track, (meter.maxWidth + 2) * widthRatio)
        meter.widthRatio = widthRatio
    end
    local flat = meter.flat
    if flat then
        local useFlat = flat.allThemes or activePalette == THEMES.matrix
        flat.track:SetHidden(not useFlat)
        meter.track.left:SetHidden(useFlat)
        meter.track.middle:SetHidden(useFlat)
        meter.track.right:SetHidden(useFlat)
        if useFlat then
            meter.control:SetHidden(true)
            local width = math.max(0, (meter.maxWidth + 2) * widthRatio - 2)
            flat.fill:SetHidden(ratio <= 0)
            flat.fill:SetWidth(math.max(1, width * ratio))
            if flat.gradient then
                flat.fill:SetGradientColors(ORIENTATION_HORIZONTAL, red * 0.48, green * 0.58, blue * 0.76, alpha,
                    red, green, blue, alpha)
            else
                flat.fill:SetColor(red, green, blue, alpha)
            end
            return
        end
    end
    meter.control:SetHidden(ratio <= 0)
    SetCapsuleWidth(meter, math.max(1, meter.maxWidth * widthRatio * ratio))
    meter.left:SetColor(red, green, blue, alpha)
    meter.middle:SetColor(red, green, blue, alpha)
    meter.right:SetColor(red, green, blue, alpha)
end

local function CreateResource(parent, name, x, y, width, primary, color, shortName)
    local heightScale = playerLayout.attributeHeightScale
    local labelHeight = 14
    local height = (primary and 42 or 26) * heightScale
    local control = Control(parent, CT_CONTROL, width, height, x, y)
    local title = Label(control, width - 44, labelHeight, 0, 0, primary and 14 or 12, COLORS.text, nil, true, true)
    if color then
        matrix.resourceTitles[title] = color
        if activePalette == THEMES.matrix then title:SetColor(unpack(ThemeColor(color))) end
    end
    matrix.Caption(title, name, shortName)
    return {
        control = control,
        title = title,
        value = Label(control, 52, labelHeight, width - 52, 0, primary and 13 or 12, COLORS.text, TEXT_ALIGN_RIGHT, false, true),
        meter = CreateMeter(control, width, (primary and 11 or 5) * heightScale, 0, labelHeight,
            "gradient", not primary and 8 * heightScale or nil),
        detail = primary and Label(control, width, 9, 0, 22.5, 9, COLORS.muted, TEXT_ALIGN_RIGHT),
    }
end

function playerLayout.ResizeMeter(meter, width)
    meter.maxWidth = width - 2
    local fillBounds = controlLayout[meter.control]
    if fillBounds then fillBounds.width = meter.maxWidth end
    local trackBounds = controlLayout[meter.track.control]
    local widthRatio = trackBounds and trackBounds.layout.widthRatio or 1
    if trackBounds then trackBounds.width = width end
    SetCapsuleWidth(meter.track, width * widthRatio)
    local flat = meter.flat
    if flat and not flat.track:IsHidden() then meter.track.middle:SetHidden(true) end
    if meter.fillRatio then
        SetCapsuleWidth(meter, math.max(1, meter.maxWidth * widthRatio * meter.fillRatio))
        if flat then flat.fill:SetWidth(math.max(1, (width * widthRatio - 2) * meter.fillRatio)) end
    end
end

local function ResizeResource(resource, width, titleReserve)
    if controlLayout[resource.control].width == width then return end
    local valueWidth = math.min(52, width / 2)
    SetLayoutWidth(resource.control, width)
    SetLayoutWidth(resource.title, math.max(1, width - (titleReserve or 44)))
    SetLayoutWidth(resource.value, valueWidth)
    SetLayoutX(resource.value, width - valueWidth)
    if resource.detail then SetLayoutWidth(resource.detail, width) end
    playerLayout.ResizeMeter(resource.meter, width)
end

local function ResizeAttributeLayout(view, contentWidth, rowProgress, columnProgress, explorationHeight)
    local healthWidth, sideWidth = HealthSectionWidth(), RESOURCE_SIDE_WIDTH
    local defaultWidth = ResourceLayoutWidth(healthWidth)
    local layoutWidth = contentWidth or defaultWidth
    local paddingX, paddingY = playerLayout:AttributePadding()
    local secondaryY = 42 * playerLayout.attributeHeightScale
    local magicka, health, stamina = unpack(view.primary)
    local staminaY, xpX, xpY = 0, 0, secondaryY

    if contentWidth then
        local columnScale = (layoutWidth - 2 * RESOURCE_GAP) / (defaultWidth - 2 * RESOURCE_GAP)
        sideWidth, healthWidth = sideWidth * columnScale, healthWidth * columnScale
    end
    local healthX = sideWidth + RESOURCE_GAP
    local mountX = healthX + healthWidth + RESOURCE_GAP
    local staminaX, movementWidth = mountX, sideWidth
    if contentWidth then
        local mix = playerLayout.mode.Mix
        local splitWidth = (layoutWidth - RESOURCE_GAP) / 2
        local explorationY = (explorationHeight - 2 * paddingY - stamina.control:GetHeight()) / 2
        movementWidth = mix(splitWidth, sideWidth, columnProgress)
        staminaX = mix(0, staminaX, columnProgress)
        xpX = mix(splitWidth + RESOURCE_GAP, 0, columnProgress)
        staminaY = mix(explorationY, staminaY, rowProgress)
        xpY = mix(explorationY, xpY, rowProgress)
    end

    ResizeResource(magicka, sideWidth)
    ResizeResource(health, healthWidth)
    ResizeResource(stamina, movementWidth, view.showingMount and 32 or 44)
    ResizeResource(view.xp, movementWidth)
    ResizeResource(view.shield, healthWidth)
    ResizeResource(view.mount, sideWidth)
    for _, section in ipairs({
        {health, healthX, 0}, {stamina, staminaX, staminaY}, {view.xp, xpX, xpY},
        {view.shield, healthX, secondaryY}, {view.mount, mountX, secondaryY},
    }) do
        local resource, x, y = unpack(section)
        local bounds = controlLayout[resource.control]
        if bounds.x ~= x or bounds.y ~= y then AnchorControl(resource.control, TOPLEFT, view.card, x, y) end
    end

    if controlLayout[view.card].width ~= layoutWidth then SetLayoutWidth(view.card, layoutWidth) end
    if not contentWidth then
        if controlLayout[view.control].width ~= layoutWidth then SetLayoutWidth(view.control, layoutWidth) end
        local cardBounds = controlLayout[view.card]
        if cardBounds.y ~= 0 then AnchorControl(view.card, TOP, view.control, 0, 0) end
        local backgroundWidth = layoutWidth + 2 * paddingX
        local backgroundBounds = controlLayout[view.background]
        if backgroundBounds.width ~= backgroundWidth then SetLayoutWidth(view.background, backgroundWidth) end
        if backgroundBounds.x ~= -paddingX or backgroundBounds.y ~= -paddingY then
            AnchorControl(view.background, TOPLEFT, view.card, -paddingX, -paddingY)
        end
    end
    return layoutWidth
end

local function CreateAttributePanel(parent)
    local healthWidth = HealthSectionWidth()
    local width = ResourceLayoutWidth(healthWidth)
    local height = RESOURCE_PANEL_HEIGHT * playerLayout.attributeHeightScale
    local secondaryY = 42 * playerLayout.attributeHeightScale
    local control = Control(parent, CT_CONTROL, width, height, 0, 0)
    local card = Control(control, CT_CONTROL, width, height, 0, 0)
    AnchorControl(card, TOP, control, 0, 0)
    local paddingX, paddingY = playerLayout:AttributePadding()
    local background = Backdrop(card, width + 2 * paddingX, height + 2 * paddingY,
        -paddingX, -paddingY, COLORS.panel, COLORS.border)
    matrix.RoundPanel(background)
    local healthX = RESOURCE_SIDE_WIDTH + RESOURCE_GAP
    local staminaX = healthX + healthWidth + RESOURCE_GAP
    local magicka = CreateResource(card, "Magicka", 0, 0, RESOURCE_SIDE_WIDTH, true, COLORS.magicka)
    local health = CreateResource(card, "Health", healthX, 0, healthWidth, true, COLORS.green)
    local stamina = CreateResource(card, "Stamina", staminaX, 0, RESOURCE_SIDE_WIDTH, true, COLORS.stamina)
    for _, resource in ipairs({magicka, health}) do
        local line = matrix.Decoration(matrix.Solid(resource.control, DL_BACKGROUND, 0.17, 0.36, 0.24, 1))
        line:SetDimensions(1, 29 * playerLayout.attributeHeightScale)
        line:SetAnchor(TOPLEFT, resource.control, TOPRIGHT, 3, 0)
    end
    magicka.power, magicka.color = POWER_MAGICKA, COLORS.magicka
    health.power = POWER_HEALTH
    stamina.power, stamina.color = POWER_STAMINA, COLORS.stamina
    return {
        control = control, card = card, background = background, primary = { magicka, health, stamina },
        xp = CreateResource(card, "XP", 0, secondaryY, RESOURCE_SIDE_WIDTH, false),
        alertScale = 1, alertHeight = height,
        shield = CreateResource(card, "Shield", healthX, secondaryY, healthWidth, false),
        mount = CreateResource(card, "Mount Stamina", staminaX, secondaryY, RESOURCE_SIDE_WIDTH, false, nil, "MOUNT"),
    }
end

local function FormatBuffTime(seconds)
    if seconds >= 3600 then
        local hours = math.floor(seconds / 3600)
        return hours .. "h", string.format("%d:%02d:%02d", hours, math.floor(seconds / 60) % 60, seconds % 60)
    end
    if seconds >= 60 then return math.ceil(seconds / 60) .. "m", string.format("%d:%02d", math.floor(seconds / 60), seconds % 60) end
    return tostring(seconds), seconds .. "s"
end

local function ReadFoodStatus()
    local library = LIB_FOOD_DRINK_BUFF or LibFoodDrinkBuff
    local classify = library and type(library.IsAbilityAFoodOrDrinkBuff) == "function"
        and library.IsAbilityAFoodOrDrinkBuff
    local libraryFoodId, banditsFoodId
    if not classify and library and type(library.GetFoodBuffInfos) == "function" then
        local _, _, id = library:GetFoodBuffInfos(PLAYER)
        libraryFoodId = id
    end
    if BUI and type(BUI.GetFoodBuff) == "function" then
        local _, id = BUI.GetFoodBuff()
        banditsFoodId = id
    end

    local now = GetGameTimeSeconds()
    local activeId, activeName, latestEnd = nil, nil, now
    for index = 1, GetNumBuffs(PLAYER) do
        local name, _, ends, _, _, _, _, effectType, _, _, id = GetUnitBuffInfo(PLAYER, index)
        if id and id > 0 and effectType ~= BUFF_EFFECT_TYPE_DEBUFF and
            (not ends or ends == 0 or ends > now) and
            (FOOD_EFFECT_IDS[id] or id == libraryFoodId or id == banditsFoodId or
                (classify and classify(library, id))) then
            if not activeId or (ends and ends > latestEnd) then
                activeId, activeName = id, name
                latestEnd = math.max(latestEnd, ends or 0)
            end
        end
    end
    if not activeId then return nil end
    if not activeName or activeName == "" then activeName = GetAbilityName(activeId, PLAYER) end
    local name = activeName and activeName ~= "" and zo_strformat("<<C:1>>", activeName) or "Active"
    return name, latestEnd > now and latestEnd - now or nil
end

local function ReadEquipmentCondition(visitItem)
    local lowest
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local condition = GetItemCondition(BAG_WORN, slot)
            lowest = math.min(lowest or 100, condition)
            if visitItem then visitItem(slot, condition) end
        end
    end
    return lowest
end

function indicatorLayout.HasContent()
    return settings.showUpkeepFood or settings.showUpkeepGear or settings.showUpkeepBackpack or settings.showUpkeepBank
        or settings.showReloadButton
        or settings.showInventoryShortcuts and (settings.showEatShortcut or settings.showDrinkShortcut or settings.showRepairShortcut)
end

function indicatorLayout.SetCapacity(label, bag, extraBag, threshold)
    local used, capacity = GetNumBagUsedSlots(bag), GetBagUseableSize(bag)
    if extraBag then
        used = used + GetNumBagUsedSlots(extraBag)
        capacity = capacity + GetBagUseableSize(extraBag)
    end
    local available = math.max(0, capacity - used)
    local text = "–"
    if capacity > 0 then
        if settings.upkeepCapacityFormat == "free" then
            text = NumberText(available) .. " free"
        elseif settings.upkeepCapacityFormat == "percent" then
            text = PercentText(used / capacity)
        else
            local separator = activePalette == THEMES.matrix and "/" or " / "
            text = NumberText(used) .. separator .. NumberText(capacity)
        end
    end
    label:SetText(text)
    local warn = threshold > 0 and capacity > 0 and available <= threshold
    SetThemedColor(label, warn and COLORS.cooldownText or COLORS.text)
end

function indicatorLayout.UpdateFood(foodName, foodTime)
    local showTimer = settings.showFoodCountdown and foodTime ~= nil
    local timerWidth = 0
    if showTimer then
        local seconds = math.ceil(foodTime)
        local short, clock = FormatBuffTime(seconds)
        local time = settings.upkeepFoodTimerFormat == "compact" and seconds >= 60 and short or clock
        local timerText = "·  " .. time
        timerWidth = math.ceil(indicators.foodTimer:GetStringWidth(timerText)) + 2
        indicators.foodTimer:SetWidth(timerWidth)
        indicators.foodTimer:SetText(timerText)
    end
    indicators.foodTimer:SetHidden(not showTimer)
    local statusX = activePalette == THEMES.matrix and 105 or indicatorLayout.statusX
    local statusWidth = indicatorLayout.width - statusX - indicatorLayout.inset
    local nameWidth = statusWidth - (showTimer and timerWidth + 6 or 0)
    local nameLabel = indicators.readouts.food.value
    local nameText = foodName or "Eat or Drink"
    if nameLabel:GetText() ~= nameText or nameLabel:GetWidth() ~= nameWidth then
        nameLabel:SetWidth(nameWidth)
        SetFontForWidth(nameLabel, BOLD, 12, 1)
        local textWidth = nameLabel:GetStringWidth(nameText)
        if textWidth > nameWidth then
            SetFontForWidth(nameLabel, BOLD, math.max(10, math.floor(12 * nameWidth / textWidth)), 1)
        end
        nameLabel:SetText(nameText)
    end
    local expiresSoon = foodTime and foodTime <= settings.foodExpiryWarningMinutes * 60
    local warn = expiresSoon or not foodName and settings.warnMissingFood
    SetThemedColor(nameLabel, warn and COLORS.cooldownText or COLORS.text)
    SetThemedColor(indicators.foodTimer, expiresSoon and COLORS.cooldownText or COLORS.text)
end

function indicatorLayout.UpdateGear(condition, repair)
    local terse = activePalette == THEMES.matrix or settings.upkeepGearFormat == "percent"
    local text = terse and "–" or "No repairable gear"
    if condition then
        text = condition .. "%"
        if not terse then text = (repair and "Repair gear" or "OK") .. "  ·  " .. text end
    end
    local label = indicators.readouts.gear.value
    label:SetText(text)
    SetThemedColor(label, repair and COLORS.cooldownText or COLORS.text)
end

function playerLayout:ShowUpkeepPanel()
    if self:PanelHidden("upkeep") then return false end
    if self:IsMode() and self.editor.active then return true end
    return self:UpkeepVisible() and (not self:IsMode() or self.mode.progress < 1)
end

local function UpdateIndicators(foodName, foodTime)
    if not playerLayout:ShowUpkeepPanel() then return end

    local condition, repair
    if settings.showUpkeepFood then
        indicatorLayout.UpdateFood(foodName, foodTime)
    end
    if settings.showUpkeepGear then
        condition = ReadEquipmentCondition()
        repair = condition and condition < settings.repairWarningPercent
        indicatorLayout.UpdateGear(condition, repair)
    end
    if settings.showUpkeepBackpack then
        indicatorLayout.SetCapacity(indicators.readouts.bag.value, BAG_BACKPACK, nil, settings.lowBagSpaceWarning)
    end
    if settings.showUpkeepBank then
        indicatorLayout.SetCapacity(indicators.readouts.bank.value, BAG_BANK, BAG_SUBSCRIBER_BANK, settings.lowBankSpaceWarning)
    end
    playerLayout.trace.Sample("upkeep", "food-active", foodTime ~= nil, "condition", condition, "repair-needed", repair == true)
end

function indicatorLayout.HeightScale()
    return playerLayout:IsMode() and 0.8 or 1
end

function matrix.PositionIndicators()
    local panel = indicators.control
    local heightScale = indicatorLayout.HeightScale()
    local mode, editor = playerLayout:IsMode(), playerLayout.editor
    local isMatrix = activePalette == THEMES.matrix
    local showShortcuts, showReload = settings.showInventoryShortcuts, settings.showReloadButton
    local buttons = indicators.buttons
    local shortcutCount = 0
    for _, shortcut in ipairs(buttons.shortcuts) do
        if showShortcuts and settings[shortcut.key] then shortcutCount = shortcutCount + 1 end
    end
    local showButtons = shortcutCount > 0 or showReload or mode
    local paddingX = isMatrix and indicatorLayout.matrixPaddingX or 0
    local paddingY = isMatrix and indicatorLayout.matrixPaddingY or 0
    local inset, contentWidth = indicatorLayout.inset, indicatorLayout.width
    local width = contentWidth + 2 * paddingX
    local preferredScale = playerLayout.panels:Scale("upkeep") * playerLayout.panels:ModeScale()
    local showBag, showBank = settings.showUpkeepBackpack, settings.showUpkeepBank
    local showSummary = settings.showUpkeepGear or showBag or showBank
    local summaryHeight = isMatrix and (showSummary and 26 or 0)
        or (settings.showUpkeepGear and 19 or 0) + ((showBag or showBank) and 22 or 0)
    local naturalHeight = (5 + (settings.showUpkeepFood and (isMatrix and 24 or 19) or 0)
        + summaryHeight + 2 * paddingY + (showButtons and 25 or 0) + (isMatrix and 0 or 1)) * heightScale
    local physicalWidth, physicalHeight = width * preferredScale, naturalHeight * preferredScale
    if mode then
        physicalWidth = Clamp(editor:Get("upkeepWidth", true, physicalWidth), math.min(215, root:GetWidth() * 0.2), root:GetWidth() * 0.8)
        physicalHeight = Clamp(editor:Get("upkeepHeight", false, physicalHeight), 32, math.max(32, root:GetHeight() * 0.25))
    end
    local scale = math.min(preferredScale, physicalHeight / naturalHeight, physicalWidth / 165)
    local widthRatio = physicalWidth / (width * scale)
    local yInset = (physicalHeight / scale - naturalHeight) / 2
    indicators.layoutScale, indicators.preferredScale = scale, preferredScale
    indicators.naturalWidth = width * preferredScale
    local function Position(control, point, x, y)
        AnchorControl(control, point, panel, x * widthRatio, y * heightScale + yInset)
    end
    local y = 5
    local function PositionReadout(readout, enabled, titleX, valueX, rightX)
        readout.title:SetHidden(not enabled)
        readout.value:SetHidden(not enabled)
        if enabled then
            Position(readout.title, TOPLEFT, titleX + paddingX, y + paddingY)
            Position(readout.value, TOPLEFT, valueX + paddingX, y + paddingY)
            readout.title:SetDimensions((valueX - titleX - 2) * widthRatio, 17 * heightScale)
            readout.value:SetDimensions((rightX - valueX) * widthRatio, 17 * heightScale)
        end
    end

    local readouts = indicators.readouts
    PositionReadout(readouts.food, settings.showUpkeepFood, inset, isMatrix and 105 or indicatorLayout.statusX, contentWidth - inset)
    if settings.showUpkeepFood then
        indicators.foodTimer:SetHeight(17 * heightScale)
        Position(indicators.foodTimer, TOPRIGHT, -inset - paddingX, y + paddingY)
        y = y + (isMatrix and 24 or 19)
    else
        indicators.foodTimer:SetHidden(true)
    end
    local showDividers = isMatrix and settings.showUpkeepDividers
    local dividers = indicators.dividers
    dividers[1]:SetHidden(not (showDividers and settings.showUpkeepFood and showSummary))
    Position(dividers[1], TOPLEFT, inset + paddingX, y - 4 + paddingY)
    local columns = 0
    if isMatrix then
        local positions = {{inset, 43, 82}, {108, 140, 200}, {227, 270, contentWidth - inset}}
        if not (settings.showUpkeepGear and showBag and showBank) then
            positions = {{inset, 51, 139}, {157, 200, 288}}
        end
        for _, readout in ipairs({readouts.gear, readouts.bag, readouts.bank}) do
            local enabled = settings[readout.key]
            if enabled then columns = columns + 1 end
            PositionReadout(readout, enabled, unpack(positions[math.max(1, columns)]))
        end
        if showSummary then y = y + 26 end
    else
        PositionReadout(readouts.gear, settings.showUpkeepGear, inset, indicatorLayout.statusX, contentWidth - inset)
        if settings.showUpkeepGear then y = y + 19 end
        local leftWidth = (contentWidth - 2 * inset - 20) / 2
        local bagColumn = inset
        local bankColumn = showBag and contentWidth - inset - leftWidth or inset
        PositionReadout(readouts.bag, showBag, bagColumn, bagColumn + 82, bagColumn + leftWidth)
        PositionReadout(readouts.bank, showBank, bankColumn, bankColumn + 82, bankColumn + leftWidth)
        if showBag or showBank then y = y + 22 end
    end
    dividers[2]:SetHidden(not (showDividers and (settings.showUpkeepFood or showSummary) and showButtons))
    Position(dividers[2], TOPLEFT, inset + paddingX, y - 5 + paddingY)
    for index = 1, 2 do
        local divider = dividers[index + 2]
        divider:SetHidden(not (showDividers and columns > index))
        divider:SetHeight(12 * heightScale)
        local dividerX = columns == 2 and 148 or (index == 1 and 94 or 213)
        Position(divider, TOPLEFT, dividerX + paddingX, (settings.showUpkeepFood and 31 or 7) + paddingY)
    end
    indicators.width = physicalWidth / scale
    panel:SetDimensions(indicators.width, physicalHeight / scale)
    indicators.background:SetDimensions(indicators.width, physicalHeight / scale)
    for index = 1, 2 do dividers[index]:SetWidth((width - 2 * inset) * widthRatio) end

    local row = {}
    for _, shortcut in ipairs(buttons.shortcuts) do
        local visible = showShortcuts and settings[shortcut.key]
        shortcut.control:SetHidden(not visible)
        if visible then row[#row + 1] = {shortcut.control, buttons.width, buttons.gap} end
    end
    buttons.reload:SetHidden(not showReload)
    if showReload then row[#row + 1] = {buttons.reload, buttons.reloadWidth, buttons.reloadGap} end
    buttons.edit:SetHidden(not mode)
    buttons.preview:SetHidden(not (mode and editor.active))
    if mode then
        buttons.editLabel:SetText(editor.active and "Done" or "Edit")
        row[#row + 1] = {buttons.edit, 44, buttons.gap}
        if editor.active then
            buttons.previewLabel:SetText(editor.preview and "Explore" or "Combat")
            row[#row + 1] = {buttons.preview, 80, buttons.gap}
        end
    end
    local rowWidth = 0
    for index, item in ipairs(row) do rowWidth = rowWidth + item[2] + (index > 1 and item[3] or 0) end
    local fit = math.min(1, (width - 2 * inset) / math.max(1, rowWidth))
    local x = (width - rowWidth * fit) / 2
    for index, item in ipairs(row) do
        local control, buttonWidth, gap = unpack(item)
        if index > 1 then x = x + gap * fit end
        control:SetDimensions(buttonWidth * fit * widthRatio, buttons.height * heightScale)
        Position(control, TOPLEFT, x, y + paddingY)
        x = x + buttonWidth * fit
    end
end

local function AnchorIndicators()
    local panel = indicators.control
    local scale = indicators.layoutScale
    if panel:GetScale() ~= scale then
        panel:SetScale(scale)
        indicatorLayout.target:ApplyLayout()
    end
    local compass = matrix.compass
    if playerLayout:IsMode() then
        local reference = compass.active and compass.panel or compass.available and ZO_CompassFrame
        if reference then
            playerLayout:AnchorPanelAt(panel, reference, {point = TOP, relativePoint = BOTTOM, x = 0, y = select(2, playerLayout.HudEdgeInset())})
        else
            local _, insetY = playerLayout.HudEdgeInset()
            playerLayout:AnchorPanelAt(panel, root, {point = TOP, x = 0, y = insetY})
        end
        return
    end
    if settings.indicatorPosition then
        playerLayout:AnchorPanelAt(panel, root, settings.indicatorPosition)
        return
    end
    panel:ClearAnchors()
    if matrix.compass.active then
        panel:SetAnchor(TOP, matrix.compass.panel, BOTTOM, 0, playerLayout.panels:PanelGap())
    elseif ZO_CompassFrame then
        panel:SetAnchor(TOP, ZO_CompassFrame, BOTTOM, 0, playerLayout.panels:PanelGap())
    else
        panel:SetAnchor(TOP, root, TOP, 0, 84)
    end
end

function matrix.AnchorCompass()
    local compass, frame = matrix.compass, ZO_CompassFrame
    if not frame then return end
    local panels = playerLayout.panels
    local pin = compass.available and playerLayout:IsMode()
    local position = pin and compass.modePosition or compass.active and settings.compassPosition
    if compass.active or pin then
        compass.defaultScale = compass.defaultScale or frame:GetScale()
        local baseScale = compass.defaultScale * (compass.active and panels:Scale("compass") or 1)
        local scale = baseScale * (pin and panels:ModeScale() or 1)
        if frame:GetScale() ~= scale then frame:SetScale(scale) end
    elseif compass.defaultScale then
        frame:SetScale(compass.defaultScale)
        compass.defaultScale = nil
    end
    if pin then
        compass.nativeDimensions = compass.nativeDimensions or {frame:GetDimensions()}
        local extra = compass.active and 26 or 0
        local scale = frame:GetScale()
        local width, height = unpack(compass.nativeDimensions)
        local editor = playerLayout.editor
        width = Clamp(editor:Get("compassWidth", true, (width + extra) * scale), math.min(220, root:GetWidth() * 0.2),
            root:GetWidth() * 0.8) / scale - extra
        height = Clamp(editor:Get("compassHeight", false, (height + extra) * scale), (16 + extra) * scale,
            math.max((16 + extra) * scale, root:GetHeight() * 0.13)) / scale - extra
        if frame:GetWidth() ~= width or frame:GetHeight() ~= height then frame:SetDimensions(width, height) end
        local _, insetY = playerLayout.HudEdgeInset()
        position.y = insetY + (compass.active and frame:GetTop() - compass.panel:GetTop() or 0)
    elseif compass.nativeDimensions then
        frame:SetDimensions(unpack(compass.nativeDimensions))
        compass.nativeDimensions = nil
    end
    playerLayout:AnchorPanelAt(frame, GuiRoot, position, compass)
end

function matrix.CreateCompass(native)
    local compass = matrix.compass
    local panel = Backdrop(native, 1, 1, 0, 0, COLORS.panel, COLORS.border)
    panel:ClearAnchors()
    panel:SetAnchor(TOPLEFT, native, TOPLEFT, -13, -2)
    panel:SetAnchor(BOTTOMRIGHT, native, BOTTOMRIGHT, 13, 24)
    panel:SetDrawTier(DT_LOW)
    panel:SetMouseEnabled(false)
    matrix.RoundPanel(panel)
    compass.panel = panel
    local panels = playerLayout.panels
    local target = panels:PositionTarget(ZO_CompassFrame, "compassPosition", matrix.AnchorCompass)
    panels:EnableResize(target, "compass", matrix.AnchorCompass)
    panels:Bind(panel, target)
    panels:AddCorners(panel)

    local heading = Label(panel, compass.headingWidth, 17, 0, 0, 14, COLORS.gold, TEXT_ALIGN_CENTER, true, true)
    AnchorControl(heading, BOTTOM, panel, 0, -5)
    compass.heading = heading
    for row = 0, 4 do
        local caret = matrix.Solid(panel, DL_CONTROLS, 0.53, 1, 0.69, 1)
        caret:SetDimensions(9 - 2 * row, 1)
        caret:SetAnchor(TOP, panel, TOP, 0, 6 + row)
    end

    compass.ticks = {}
    local tickRadius = math.ceil(compass.halfSpan / compass.step)
    for offset = -tickRadius, tickRadius do
        local mark = matrix.Solid(panel, DL_CONTROLS, 0.51, 0.78, 0.63, 0.70)
        local label = Label(panel, compass.tickLabelWidth, 16, 0, 0, 11, COLORS.muted, TEXT_ALIGN_CENTER, false, true)
        compass.ticks[#compass.ticks + 1] = {offset = offset * compass.step, mark = mark, label = label}
    end
end

function matrix.SetCompassChromeHidden(hidden)
    local originalAlpha = matrix.compass.originalAlpha
    if hidden then
        for _, name in ipairs({"ZO_CompassFrameCenter", "ZO_CompassFrameLeft", "ZO_CompassFrameRight",
                "BUI_Compass_Edge"}) do
            local control = _G[name]
            if control then
                originalAlpha[control] = control:GetAlpha()
                control:SetAlpha(0)
            end
        end
    else
        for control, alpha in pairs(originalAlpha) do
            control:SetAlpha(alpha)
            originalAlpha[control] = nil
        end
    end
end

function matrix.UpdateCompassBossBar()
    local compass, frame = matrix.compass, COMPASS_FRAME
    if not frame or not frame.SetBossBarHiddenForReason then return false end

    if compass.bossBarFrame ~= frame then
        compass.bossBarFrame = frame
        compass.bossBarSuppressed = false
        -- Native HUD styles reapply their offsets when boss state or input mode changes.
        SecurePostHook(frame, "ApplyStyle", function()
            if playerLayout:IsMode() and compass.available then matrix.AnchorCompass() end
        end)
    end

    local suppressed = playerLayout:IsMode()
    if compass.bossBarSuppressed ~= suppressed then
        compass.bossBarSuppressed = suppressed
        frame:SetBossBarHiddenForReason(ADDON, suppressed)
    end
    return suppressed
end

function matrix.UpdateCompass(refreshLayout)
    local compass = matrix.compass
    local native = ZO_Compass
    local bossBarSuppressed = matrix.UpdateCompassBossBar()
    local bossBarShowing = not bossBarSuppressed and COMPASS_FRAME and COMPASS_FRAME:GetBossBarActive()
    local available = not not (ticking and native and ZO_CompassFrame
        and not native:IsControlHidden() and not ZO_CompassFrame:IsControlHidden()
        and not bossBarShowing)
    local availabilityChanged = compass.available ~= available
    compass.available = available
    local active = available and settings.replaceDefaultCompass and activePalette == THEMES.matrix
    local appearanceChanged = active ~= compass.active
    if appearanceChanged then
        if active and not compass.panel then matrix.CreateCompass(native) end
        compass.active = active
        if compass.panel then compass.panel:SetHidden(not active) end
        matrix.SetCompassChromeHidden(active)
    end
    if appearanceChanged or availabilityChanged or refreshLayout then
        matrix.AnchorCompass()
        AnchorIndicators()
    end
    playerLayout:FadeModeCompass()
    if not active then return end

    local cameraHeading = GetPlayerCameraHeading()
    if not cameraHeading then return end
    -- ESO camera yaw increases counterclockwise. Bearings increase clockwise from north.
    local bearing = -math.deg(cameraHeading) % 360
    local width = native:GetWidth()
    if width <= 0 then return end
    local degrees = math.floor(bearing + 0.5) % 360
    if degrees ~= compass.degrees then
        local direction = compass.directions[math.floor((bearing + 22.5) / 45) % 8 + 1]
        compass.heading:SetText(string.format("%s %03d°", direction, degrees))
        compass.degrees = degrees
    end
    if bearing == compass.bearing and width == compass.width then return end
    compass.bearing, compass.width = bearing, width

    local base = math.floor(bearing / compass.step) * compass.step
    local pixelsPerDegree = width / (2 * compass.halfSpan)
    local headingClearance = (compass.headingWidth + compass.tickLabelWidth) / 2 + 5
    for _, tick in ipairs(compass.ticks) do
        local angle = base + tick.offset
        local number = angle % 360
        local delta = angle - bearing
        local x = delta * pixelsPerDegree
        local inside = math.abs(delta) <= compass.halfSpan
        local cardinal = number % 90 == 0
        local showMark = inside and math.abs(x) >= 7
        if showMark then
            local markWidth, markHeight = cardinal and 2 or 1, number % 15 == 0 and 7 or 4
            if tick.markWidth ~= markWidth or tick.markHeight ~= markHeight then
                tick.mark:SetDimensions(markWidth, markHeight)
                tick.markWidth, tick.markHeight = markWidth, markHeight
            end
            AnchorControl(tick.mark, TOP, compass.panel, x, 7)
        end
        if showMark ~= tick.showMark then
            tick.mark:SetHidden(not showMark)
            tick.showMark = showMark
        end
        local showLabel = inside and math.abs(x) >= headingClearance and (cardinal or number % 30 == 0)
        if showLabel then
            AnchorControl(tick.label, BOTTOM, compass.panel, x, -5)
            if tick.number ~= number then
                local text = cardinal and compass.directions[number / 45 + 1] or string.format("%03d", number)
                tick.label:SetText(text)
                tick.number = number
            end
        end
        if showLabel ~= tick.showLabel then
            tick.label:SetHidden(not showLabel)
            tick.showLabel = showLabel
        end
    end
end

function indicatorLayout.CloseShortcuts()
    hud.consumables:Close()
    hud.equipmentRepair:Close()
end

function playerLayout:CreatePerformanceMonitor()
    local width, height, detailHeight = 256, 30, 84
    local panel = Control(root, CT_CONTROL, width, height, 0, 0)
    panel:SetClampedToScreen(true)
    panel:SetHidden(true)
    local background = Backdrop(panel, width, height, 0, 0, COLORS.panel, COLORS.border)
    background:ClearAnchors()
    background:SetAnchorFill(panel)
    matrix.RoundPanel(background)

    local fpsTitle = Label(panel, 30, height, 14, 0, 13, COLORS.gold, nil, true, true)
    local pingTitle = Label(panel, 36, height, 102, 0, 13, COLORS.gold, nil, true, true)
    matrix.Caption(fpsTitle, "FPS")
    matrix.Caption(pingTitle, "Ping")
    local divider = matrix.Solid(panel, DL_BACKGROUND, 0.17, 0.36, 0.24, 1)
    divider:SetDimensions(1, 14)
    AnchorControl(divider, TOPLEFT, panel, 91, 8)
    local title = Label(panel, 136, height, 14, 0, 13, COLORS.gold, nil, true, true)
    matrix.Caption(title, "Performance")

    local details = Control(panel, CT_CONTROL, width, detailHeight, 0, height)
    local monitor = {
        control = panel,
        fps = Label(panel, 42, height, 42, 0, 14, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
        ping = Label(panel, 68, height, 134, 0, 14, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
        details = details, collapsedHeight = height, fullWidth = width,
        fpsTitle = fpsTitle, pingTitle = pingTitle, title = title, divider = divider,
        history = {}, bars = {}, graphHeight = 38,
    }
    self.performanceMonitor = monitor

    local toggle, toggleLabel = CreateHudButton(panel, 30, 24, width - 42, 3, function()
        if self:IsMode() or not settings.performanceShowHistoryButton or not settings.performanceShowHistory then return end
        settings.performanceMonitorExpanded = not settings.performanceMonitorExpanded
        self:ApplyPerformanceMonitorExpansion()
        self.panels:Arrange()
    end, {rounded = true, text = COLORS.gold})
    monitor.toggle, monitor.toggleLabel = toggle, toggleLabel
    toggle:SetHandler("OnMouseEnter", function(control)
        local hint = settings.performanceMonitorExpanded and "Hide performance history"
            or string.format("Show %d-second performance history", settings.performanceHistorySeconds)
        ZO_Tooltips_ShowTextTooltip(control, BOTTOM, hint)
    end)
    toggle:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
    toggle:SetHandler("OnEffectivelyHidden", ZO_Tooltips_HideTextTooltip)

    local rule = matrix.Solid(details, DL_BACKGROUND, 0.17, 0.36, 0.24, 1)
    rule:SetHeight(1)
    rule:SetAnchor(TOPLEFT, details, TOPLEFT, 14, 0)
    rule:SetAnchor(TOPRIGHT, details, TOPRIGHT, -14, 0)
    local graphView = Control(details, CT_CONTROL, width, 64, 0, 0)
    monitor.graphView = graphView
    monitor.graphTitle = Label(graphView, 142, 16, 14, 4, 12, COLORS.gold, nil, true, true)
    monitor.graphDuration = Label(graphView, 42, 16, 0, 0, 11, COLORS.muted, TEXT_ALIGN_RIGHT, false, true)
    AnchorControl(monitor.graphDuration, TOPRIGHT, graphView, -14, 4)

    local columns, graphWidth = 60, 180
    local graph = Backdrop(graphView, graphWidth, monitor.graphHeight, 14, 24, COLORS.counterBackground, COLORS.border)
    monitor.graph, monitor.graphWidth, monitor.graphInset = graph, graphWidth, width - graphWidth
    monitor.guide = matrix.Solid(graph, DL_BACKGROUND, 0.28, 0.48, 0.35, 0.65)
    monitor.guide:SetHeight(1)
    monitor.ceilingLabel = Label(graphView, 48, 13, 0, 0, 10, COLORS.muted, nil, false, true)
    AnchorControl(monitor.ceilingLabel, TOPRIGHT, graphView, 0, 18)
    monitor.guideLabel = Label(graphView, 48, 13, 0, 0, 10, COLORS.muted, nil, false, true)
    for index = 1, columns do
        local bar = matrix.Solid(graph, DL_CONTROLS, 0, 0, 0, 0)
        bar:SetHidden(true)
        monitor.bars[index] = bar
    end
    -- Retain two minutes of half-second samples. Changing the view does not discard history.
    for index = 1, 240 do monitor.history[index] = {frameMs = 0, ping = 0} end
    monitor.peakTitle = Label(details, 142, 16, 14, 65, 12, COLORS.gold, nil, true, true)
    monitor.peakPing = Label(details, 78, 16, 0, 0, 13, COLORS.text, TEXT_ALIGN_RIGHT, true, true)
    self:ApplyPerformanceMonitorExpansion()

    panel:SetHandler("OnUpdate", function(_, now)
        self:UpdatePerformanceMonitor(now)
        self:SamplePerformanceFrame(now)
    end)
    panel:SetHandler("OnEffectivelyHidden", function() monitor.hasPreviousFrame = false end)
end

function playerLayout:GetPerformanceSample(bucket)
    local history = self.performanceMonitor.history
    local sample = history[bucket % #history + 1]
    if sample.bucket ~= bucket then
        sample.bucket, sample.frameMs, sample.ping = bucket, 0, 0
    end
    return sample
end

function playerLayout:DrawPerformanceHistory(bucket)
    local monitor = self.performanceMonitor
    local history, peak = monitor.history, 0
    local showGraph = settings.performanceShowGraph
    local latency = settings.performanceGraphMetric == "ping"
    local limit = latency and settings.performanceLatencyCeiling or settings.performanceFrameCeiling
    local warning = latency and (settings.performanceWarnPing > 0 and settings.performanceWarnPing or 100) or 1000 / 30
    local bucketCount = settings.performanceHistorySeconds * 2
    local stride = math.ceil(bucketCount / #monitor.bars)
    local columns = bucketCount / stride
    local barStep = monitor.graphWidth / columns
    for index, bar in ipairs(monitor.bars) do
        local value = 0
        if index <= columns then
            local first = bucket - bucketCount + 1 + (index - 1) * stride
            for current = first, first + stride - 1 do
                local sample = history[current % #history + 1]
                if sample.bucket == current then
                    value = math.max(value, latency and sample.ping or sample.frameMs)
                    peak = math.max(peak, sample.ping)
                end
            end
        end
        if monitor.graphColumns ~= columns and index <= columns then
            bar:SetWidth(barStep - 1)
            bar:SetAnchor(BOTTOMLEFT, monitor.graph, BOTTOMLEFT, (index - 1) * barStep, 0)
        end
        bar:SetHidden(not showGraph or value <= 0)
        if showGraph and value > 0 then
            bar:SetHeight(math.max(1, math.min(value / limit, 1) * monitor.graphHeight))
            local color = value >= limit and COLORS.red or value >= warning and COLORS.yellow or COLORS.green
            bar:SetCenterColor(unpack(ThemeColor(color)))
        end
    end
    monitor.peakPing:SetText(peak > 0 and string.format("%.0f ms", peak) or "--")
    monitor.graphColumns, monitor.lastDrawnBucket = columns, bucket
end

function playerLayout:SamplePerformanceFrame(now)
    local monitor = self.performanceMonitor
    local bucket = math.floor(now * 2)
    if settings.performanceShowHistory and settings.performanceShowGraph then
        if monitor.hasPreviousFrame then
            local sample = self:GetPerformanceSample(bucket)
            sample.frameMs = math.max(sample.frameMs, GetFrameDeltaTimeSeconds() * 1000)
        end
        monitor.hasPreviousFrame = true
    else
        monitor.hasPreviousFrame = false
    end
    if not monitor.details:IsHidden() and monitor.lastDrawnBucket ~= bucket then
        self:DrawPerformanceHistory(bucket)
    end
end

function playerLayout:ApplyPerformanceMonitorExpansion()
    local monitor = self.performanceMonitor
    local mode = self:IsMode()
    local showGraph, showPeak = settings.performanceShowGraph, settings.performanceShowPeakPing
    local history = settings.performanceShowHistory and (showGraph or showPeak)
    local expanded = history and (mode and settings.performanceExpandInGeurtsy or not mode and settings.performanceMonitorExpanded)
    local showToggle = history and not mode and settings.performanceShowHistoryButton
    local showFps, showPing = settings.performanceShowFps, settings.performanceShowPing
    local detailHeight = showGraph and (showPeak and 84 or 65) or 24
    local width = monitor.fullWidth
    if not expanded and (not showFps or not showPing) then
        width = (showPing and 128 or 106) + (showToggle and 34 or 0)
        if not showFps and not showPing then width = 168 end
    end
    monitor.presentationShown = showFps or showPing or expanded or showToggle
    monitor.baseWidth, monitor.toggleShown = width, showToggle
    monitor.naturalHeight = monitor.collapsedHeight + (expanded and detailHeight or 0)
    monitor.control:SetHeight(monitor.naturalHeight)
    monitor.fpsTitle:SetHidden(not showFps)
    monitor.fps:SetHidden(not showFps)
    monitor.pingTitle:SetHidden(not showPing)
    monitor.ping:SetHidden(not showPing)
    monitor.title:SetHidden(showFps or showPing)
    monitor.divider:SetHidden(not (showFps and showPing and activePalette == THEMES.matrix))
    AnchorControl(monitor.pingTitle, TOPLEFT, monitor.control, showFps and 102 or 14, 0)
    AnchorControl(monitor.ping, TOPLEFT, monitor.control, showFps and 134 or 46, 0)
    monitor.details:SetHidden(not expanded)
    monitor.graphView:SetHidden(not showGraph)
    monitor.peakTitle:SetHidden(not showPeak)
    monitor.peakPing:SetHidden(not showPeak)
    local peakY = showGraph and 65 or 5
    matrix.Caption(monitor.peakTitle, showGraph and "Peak ping" or string.format("Peak ping (%d s)", settings.performanceHistorySeconds))
    AnchorControl(monitor.peakTitle, TOPLEFT, monitor.details, 14, peakY)
    AnchorControl(monitor.peakPing, TOPRIGHT, monitor.details, -14, peakY)
    monitor.toggle:SetHidden(not showToggle)
    AnchorControl(monitor.toggle, TOPRIGHT, monitor.control, -12, 3)
    monitor.title:SetWidth((monitor.layoutWidth or width) - 28 - (showToggle and 34 or 0))
    monitor.toggleLabel:SetText(expanded and "-" or "+")

    local latency = settings.performanceGraphMetric == "ping"
    local ceiling = latency and settings.performanceLatencyCeiling or settings.performanceFrameCeiling
    local reference = latency and (settings.performanceWarnPing > 0 and settings.performanceWarnPing or 100)
        or 1000 / settings.performanceReferenceFps
    local showGuide = settings.performanceShowGuide and reference < ceiling
    matrix.Caption(monitor.graphTitle, latency and "Latency" or "Frame time")
    monitor.graphDuration:SetText(string.format("%d s", settings.performanceHistorySeconds))
    monitor.ceilingLabel:SetText(string.format("%d+ ms", ceiling))
    monitor.guide:SetHidden(not showGuide)
    monitor.guideLabel:SetHidden(not showGuide)
    if showGuide then
        local guideY = monitor.graphHeight * (1 - reference / ceiling)
        AnchorControl(monitor.guide, TOPLEFT, monitor.graph, 0, guideY)
        monitor.guide:SetAnchor(TOPRIGHT, monitor.graph, TOPRIGHT, 0, guideY)
        AnchorControl(monitor.guideLabel, TOPRIGHT, monitor.graphView, 0, 18 + guideY)
        monitor.guideLabel:SetText(string.format(latency and "%.0f" or "%.1f", reference))
    end
    self:SizePerformanceMonitor()
    local now = GetFrameTimeSeconds()
    self:UpdatePerformanceMonitor(now, true)
    if expanded then self:DrawPerformanceHistory(math.floor(now * 2)) end
end

function playerLayout.HudEdgeInset()
    local left, top, right, bottom = GuiRoot:GetScreenRect()
    local width, height = right - left, bottom - top
    local pixels = 2
    return width > 0 and pixels * GuiRoot:GetWidth() / width or pixels,
        height > 0 and pixels * GuiRoot:GetHeight() / height or pixels
end

function playerLayout:SideColumnWidth()
    local minimap = _G.GeurtsESOBeastMinimapWindow
    local width = minimap and (minimap:GetRight() - minimap:GetLeft())
    if self:IsMode() and self.editor.saved then
        local viewport = root:GetWidth()
        local fallback = self.editor.columnDefault or (width and width > 0 and width or viewport * 0.14)
        if width and width > 0 then self.editor.columnDefault = fallback end
        return Clamp(self.editor:Get("columns", true, fallback), math.min(150, viewport * 0.16), viewport * 0.32)
    end
    if width and width > 0 then return width end

    local paddingX = groupLayout.FramePadding()
    return (GROUP_CARD_WIDTH + 2 * paddingX) * (settings.groupWidth / settings.groupHeight) * groupLayout:ConfiguredScale()
end

function playerLayout:SizePerformanceMonitor()
    local monitor = self.performanceMonitor
    local scale = self.panels:Scale("performanceMonitor") * self.panels:ModeScale()
    local width = monitor.baseWidth
    if self:IsMode() then
        local cardWidth = self:SideColumnWidth()
        local height = Clamp(self.editor:Get("performanceHeight", false, monitor.naturalHeight * scale),
            38, math.max(38, root:GetHeight() * 0.19))
        scale = math.min(scale, cardWidth / width, height / monitor.naturalHeight)
        width = cardWidth / scale
        monitor.control:SetHeight(height / scale)
    elseif monitor.naturalHeight then
        monitor.control:SetHeight(monitor.naturalHeight)
    end
    if monitor.control:GetScale() ~= scale then monitor.control:SetScale(scale) end
    if monitor.layoutWidth == width then return end

    monitor.layoutWidth = width
    monitor.control:SetWidth(width)
    monitor.details:SetWidth(width)
    monitor.graphView:SetWidth(width)
    monitor.title:SetWidth(width - 28 - (monitor.toggleShown and 34 or 0))
    monitor.graphWidth = width - monitor.graphInset
    monitor.graph:SetWidth(monitor.graphWidth)
    monitor.graphColumns, monitor.lastDrawnBucket = nil, nil
end

function playerLayout:PositionPerformanceMonitor()
    local panel = self.performanceMonitor.control
    local position = settings.performanceMonitorPosition
    self:SizePerformanceMonitor()
    if self:IsMode() then
        local x, y = self.HudEdgeInset()
        self:AnchorPanelAt(panel, root, {point = TOPLEFT, x = x, y = y})
    else
        AnchorControl(panel, TOPLEFT, root, position and position.x or 16, position and position.y or 24)
    end
end

function playerLayout:UpdatePerformanceMonitor(now, force)
    local monitor = self.performanceMonitor
    if monitor.control:IsHidden() or not force and monitor.nextRead and now < monitor.nextRead then return end
    monitor.nextRead = now + settings.performanceUpdateMs / 1000
    local fps = settings.performanceShowFps and GetFramerate()
    local history = settings.performanceShowHistory and (settings.performanceShowGraph or settings.performanceShowPeakPing)
    local ping = (settings.performanceShowPing or history) and GetLatency()
    if settings.performanceShowFps then
        local valid = fps and fps > 0
        monitor.fps:SetText(valid and string.format("%.0f", fps) or "--")
        local warning = valid and settings.performanceWarnFps > 0 and fps <= settings.performanceWarnFps
        SetThemedColor(monitor.fps, warning and COLORS.cooldownText or COLORS.text)
    end
    if settings.performanceShowPing then
        local valid = ping and ping > 0
        monitor.ping:SetText(valid and string.format(settings.performanceShowPingUnits and "%.0f ms" or "%.0f", ping) or "--")
        local warning = valid and settings.performanceWarnPing > 0 and ping >= settings.performanceWarnPing
        SetThemedColor(monitor.ping, warning and COLORS.cooldownText or COLORS.text)
    end
    if history and ping and ping > 0 then
        local sample = self:GetPerformanceSample(math.floor(now * 2))
        sample.ping = math.max(sample.ping, ping)
    end
end

local function CreateIndicators()
    local width = indicatorLayout.width
    local panel = Control(root, CT_CONTROL, width, 1, 0, 0)
    local background = Backdrop(panel, width, 1, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(background)
    panel:SetClampedToScreen(true)
    panel:SetHandler("OnEffectivelyHidden", indicatorLayout.CloseShortcuts)
    local function CreateReadout(key, title, shortTitle)
        local caption = Label(panel, 1, 17, 0, 0, 12, COLORS.gold, nil, true, true)
        local value = Label(panel, 1, 17, 0, 0, 12, COLORS.text, TEXT_ALIGN_RIGHT, true, key ~= "showUpkeepFood")
        matrix.Caption(caption, title, shortTitle)
        return {key = key, title = caption, value = value}
    end
    local readouts = {
        food = CreateReadout("showUpkeepFood", "Food / drink"),
        gear = CreateReadout("showUpkeepGear", "Gear"),
        bag = CreateReadout("showUpkeepBackpack", "Bag space", "BAG"),
        bank = CreateReadout("showUpkeepBank", "Bank space", "BANK"),
    }
    local dividers = {}
    for index = 1, 4 do
        local divider = matrix.Solid(panel, DL_BACKGROUND, 0.17, 0.36, 0.24, 1)
        if index <= 2 then
            divider:SetDimensions(width - 2 * indicatorLayout.inset, 1)
        else
            divider:SetDimensions(1, 12)
        end
        dividers[index] = divider
    end
    indicators = {
        control = panel, background = background, readouts = readouts, dividers = dividers, width = width,
        foodTimer = Label(panel, 1, 17, 0, 0, 12, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
    }
    indicators.foodTimer:SetHidden(true)
    local buttonWidth, buttonHeight, buttonGap = 64, 19, 7
    local buttonStyle = {stretch = true}
    local reloadWidth, reloadGap = 74, 14
    local shortcuts = {}
    for index, shortcut in ipairs({
        { text = "Eat", consumable = "food", key = "showEatShortcut" },
        { text = "Drink", consumable = "drink", key = "showDrinkShortcut" },
        { text = "Repair", key = "showRepairShortcut" },
    }) do
        local button, label = CreateHudButton(panel, buttonWidth, buttonHeight, 0, 65, function()
            if shortcut.consumable then
                hud.equipmentRepair:Close()
                hud.consumables:Open(shortcut.consumable)
            else
                hud.consumables:Close()
                hud.equipmentRepair:Toggle()
            end
        end, buttonStyle)
        matrix.Caption(label, shortcut.text)
        shortcuts[index] = {control = button, key = shortcut.key}
    end
    local reload, label = CreateHudButton(panel, reloadWidth, buttonHeight, 0, 65, function()
        playerLayout.trace.Event("reload-ui")
        ReloadUI()
    end, buttonStyle)
    matrix.Caption(label, "Reload UI")
    SetThemedColor(label, COLORS.gold)
    reload:SetHandler("OnMouseEnter", function(control)
        ZO_Tooltips_ShowTextTooltip(control, BOTTOM, "Reload the ESO interface")
    end)
    reload:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
    local edit, editLabel = CreateHudButton(panel, 44, buttonHeight, 0, 0,
        function() playerLayout:EditGeurtsyLayout(false) end, buttonStyle)
    local preview, previewLabel = CreateHudButton(panel, 80, buttonHeight, 0, 0,
        function() playerLayout:EditGeurtsyLayout(true) end, buttonStyle)
    indicators.buttons = {
        shortcuts = shortcuts, reload = reload, width = buttonWidth, height = buttonHeight, gap = buttonGap,
        reloadWidth = reloadWidth, reloadGap = reloadGap, edit = edit, editLabel = editLabel,
        preview = preview, previewLabel = previewLabel,
    }
    matrix.PositionIndicators()
end

local function AddTooltipLine(tooltip, message, heading)
    if message and message ~= "" then
        local color = ThemeColor(heading and COLORS.gold or COLORS.text)
        tooltip:AddLine(message, heading and "$(BOLD_FONT)|18" or "$(MEDIUM_FONT)|14", color[1], color[2], color[3])
    end
end

local function AddTimeLine(tooltip, label, seconds)
    local _, detail = FormatBuffTime(math.ceil(seconds))
    AddTooltipLine(tooltip, label .. detail)
end

local function AddBuffDetails(tooltip, slot, now)
    local effect = slot.effect
    if not effect then return end
    if effect.boon then AddTooltipLine(tooltip, "Click to browse Mundus Boons") end
    if effect.missingBoon then return end
    if effect.harmful then AddTooltipLine(tooltip, "Debuff") end
    if settings.showBuffDescriptions then
        local description
        if effect.recallCooldown then
            description = "Time until the wayshrine recall cost returns to normal."
        elseif effect.artificialId then
            description = GetArtificialEffectTooltipText(effect.artificialId)
        elseif effect.abilityId and effect.abilityId > 0 then
            description = GetAbilityDescription(effect.abilityId)
            if effect.abilityId == ESO_PLUS_BUFF and (not description or description == "") then
                description = "ESO Plus membership benefits are active."
            end
        end
        AddTooltipLine(tooltip, description)
    end
    if settings.showBuffTooltipTiming then
        if effect.ends == math.huge then
            AddTooltipLine(tooltip, "No expiry timer")
        else
            AddTimeLine(tooltip, "Remaining: ", math.max(0, effect.ends - now))
            if effect.duration and not effect.recallCooldown then AddTimeLine(tooltip, "Duration: ", effect.duration) end
        end
    end
    if (effect.stacks or 0) > 1 then AddTooltipLine(tooltip, "Stacks: " .. effect.stacks) end
    if settings.showBuffTooltipSource and effect.castByPlayer then AddTooltipLine(tooltip, "Source: You") end
    if settings.showBuffAbilityIds and effect.abilityId and effect.abilityId > 0 then
        AddTooltipLine(tooltip, "Ability ID: " .. effect.abilityId)
    end
end

local function CloseHoveredTooltip()
    if openTooltip and hoveredSlot and openTooltip:GetOwner() == hoveredSlot.frame then ClearTooltip(openTooltip) end
    openTooltip = nil
end

local function RefreshHoveredTooltip(now)
    local slot = hoveredSlot
    if not slot then return end
    if openTooltip and openTooltip:GetOwner() ~= slot.frame then
        openTooltip, hoveredSlot = nil, nil
        return
    end
    if slot.frame:IsControlHidden() then
        CloseHoveredTooltip()
        hoveredSlot = nil
        return
    end
    local showTooltip = settings[slot.tooltipSetting] or slot.showInGeurtsyMode and playerLayout:IsMode()
    local tooltipText = showTooltip and (slot.getText and slot.getText() or slot.frame.tooltip)
    if not tooltipText then
        CloseHoveredTooltip()
        return
    end

    local link = slot.quickslotIndex and GetSlotItemLink(slot.quickslotIndex, QUICKSLOT_CATEGORY)
    local hasItem = link and link ~= "" and ItemTooltip
    local actionData, skillTooltip
    if slot.actionSlot and ACTION_BAR_ASSIGNMENT_MANAGER and
        (slot.category == HOTBAR_CATEGORY_PRIMARY or slot.category == HOTBAR_CATEGORY_BACKUP) then
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(slot.category)
        actionData = hotbar and hotbar:GetSlotData(slot.actionSlot)
        skillTooltip = actionData and actionData:GetKeyboardTooltipControl()
    end
    local actionTooltip = skillTooltip or (slot.actionSlot and AbilityTooltip)
    local tooltip = hasItem and ItemTooltip or actionTooltip or InformationTooltip
    if not tooltip then return end
    if tooltip ~= openTooltip then CloseHoveredTooltip() end
    InitializeTooltip(tooltip, slot.frame, BOTTOM, 0, -5, TOP)
    openTooltip = tooltip

    if hasItem then
        tooltip:SetLink(link)
        ZO_ItemTooltip_ClearCondition(tooltip)
        ZO_ItemTooltip_ClearCharges(tooltip)
    elseif skillTooltip then
        actionData:SetKeyboardTooltip(tooltip)
    elseif actionTooltip then
        tooltip:SetAction(slot.actionSlot, slot.category)
    else
        AddTooltipLine(tooltip, tooltipText, true)
    end
    AddBuffDetails(tooltip, slot, now)
    if slot.key then
        local binding = slot.binding or slot.key:GetText()
        if binding ~= "" then
            local action = slot.wheelSlot and "Select: " or "Hotkey: "
            AddTooltipLine(tooltip, action .. binding)
        end
    end
    if slot.effectRemaining and slot.effectRemaining > 0 then AddTimeLine(tooltip, "Active remaining: ", slot.effectRemaining / 1000) end
    if slot.cooldownRemaining and slot.cooldownRemaining > 0 then AddTimeLine(tooltip, "Cooldown: ", slot.cooldownRemaining / 1000) end
    if hasItem and slot.itemCount then AddTooltipLine(tooltip, "In inventory: " .. NumberText(slot.itemCount)) end
    if slot.quickslotIndex and slot.selected then AddTooltipLine(tooltip, "Selected quickslot") end
    if not settings.lockQuickslotAssignments and settings.allowQuickslotDrag and slot.wheelSlot and slot.quickslotIndex then
        AddTooltipLine(tooltip, "Drag to rearrange")
    end
end

local function AttachHudTooltip(slot)
    local frame = slot.frame
    frame:SetMouseEnabled(true)
    frame:SetHandler("OnMouseEnter", function()
        CloseHoveredTooltip()
        hoveredSlot = slot
        RefreshHoveredTooltip(GetFrameTimeSeconds())
    end)
    frame:SetHandler("OnMouseExit", function()
        if hoveredSlot == slot then
            CloseHoveredTooltip()
            hoveredSlot = nil
        end
    end)
end

local function CreateIcon(parent, size, x, y, border, customCounters)
    local cell = Control(parent, CT_CONTROL, size, size, x, y)
    local frame = Control(cell, CT_CONTROL, size, size, 0, 0)
    local bounds = controlLayout[frame]
    if bounds then
        bounds.square = true
        ResizeControlWidth(frame, bounds)
    end

    local art = Control(frame, CT_CONTROL, size, size, 0, 0)
    art:SetMouseEnabled(false)
    local backdrop = Backdrop(art, size, size, 0, 0, COLORS.panel, border)
    local icon = Control(art, CT_TEXTURE, size - 4, size - 4, 2, 2)
    icon:SetDrawLayer(DL_CONTROLS)
    icon:SetDrawLevel(1)
    local bevel = hud.settingsMenu.BevelButton(art, ADDON)
    bevel:SetDrawLayer(DL_CONTROLS)
    bevel:SetDrawLevel(0)
    SetThemedColor(bevel, COLORS.bevel)
    bevel:SetAlpha(border == COLORS.gold and 1 or 0.8)
    local text
    if not customCounters then
        text = Label(frame, size - 4, 14, 2, size - 15, size < 29 and 10 or 12, COLORS.text, TEXT_ALIGN_RIGHT, true)
    end
    local slot = { cell = cell, frame = frame, art = art, icon = icon, text = text, backdrop = backdrop, bevel = bevel }
    AttachHudTooltip(slot)
    return slot
end

local function SetIconTexture(slot, texture)
    if slot.iconTexture ~= texture then
        slot.icon:SetTexture(texture)
        slot.iconTexture = texture
    end
end

local function CreateBuffs(parent, columns, size, width, x, y, isPlayerStrip, rows, targetDebuffs)
    local control = Control(parent, CT_CONTROL, width, size, x, y)
    local slots = {}
    for index = 1, columns * (rows or 1) do
        local slot = CreateIcon(control, size, 0, 0, COLORS.border)
        slot.tooltipSetting = targetDebuffs and "targetDebuffTooltips" or (isPlayerStrip and "buffTooltips" or "groupBuffTooltips")
        if isPlayerStrip then
            slot.frame:SetHandler("OnMouseUp", function(_, button, upInside)
                if button == MOUSE_BUTTON_INDEX_LEFT and upInside and slot.effect and slot.effect.boon then
                    CloseHoveredTooltip()
                    hoveredSlot = nil
                    hud.boons.Open()
                end
            end)
        end
        slot.stacks = Label(slot.frame, size - 5, 10, 2, 1, 9, COLORS.gold, TEXT_ALIGN_LEFT, true)
        slot.frame:SetHidden(true)
        slots[index] = slot
    end
    return { control = control, slots = slots, columns = columns, size = size, width = width, height = 0,
        effects = {}, targetDebuffs = targetDebuffs }
end

local function BuffOrder(left, right)
    if left.boon ~= right.boon then return left.boon end
    if left.priority ~= right.priority then return left.priority < right.priority end
    if left.ends == right.ends then return left.index < right.index end
    return left.ends < right.ends
end

local function AddBuff(effects, count, name, started, ending, stacks, icon, priority, now, showPermanent)
    if not name or name == "" or not icon or icon == "" or not ending then return count end
    local permanent = ending == 0 or ending == started
    if permanent and not showPermanent then return count end
    if not permanent and ending <= now then return count end

    count = count + 1
    local effect = effects[count] or {}
    effect.name, effect.ends, effect.stacks = name, permanent and math.huge or ending, stacks
    effect.icon, effect.index, effect.priority = icon, count, priority
    effect.duration = not permanent and started and ending - started or nil
    effect.abilityId, effect.artificialId, effect.castByPlayer, effect.recallCooldown, effect.harmful = nil, nil, nil, nil, nil
    effect.boon, effect.missingBoon = false, false
    effects[count] = effect
    return count
end

local function ReadBuffs(effects, unit, now, isPlayerStrip, targetDebuffs)
    local count, hasESOPlus, recallIndex = 0, false, nil
    local showPermanent = settings.showGroupPermanentBuffs
    if targetDebuffs then showPermanent = true end
    local mundus, plusName, recallName
    if isPlayerStrip then
        showPermanent = settings.showPermanentBuffs
        mundus = {}
        for _, index in ipairs({GetUnitActiveMundusStoneBuffIndices(unit)}) do mundus[index] = true end
        plusName = GetAbilityName(ESO_PLUS_BUFF, PLAYER)
        if not plusName or plusName == "" then plusName = "ESO Plus" end
        recallName = GetAbilityName(RECALL_BUFF, PLAYER)
    end

    local function PlayerEffectPriority(effectType, started, ending, isMundus, isESOPlus, isRecall)
        if isRecall then return settings.showRecallBuff and not recallIndex and 1 or nil end
        if isESOPlus then
            return settings.showPlayerBeneficialBuffs and settings.showESOPlusBuff and not hasESOPlus and 1 or nil
        end
        if isMundus then return settings.showPlayerBeneficialBuffs and settings.showMundusBuffs and 1 or nil end
        if effectType == BUFF_EFFECT_TYPE_DEBUFF then return settings.showPlayerDebuffs and 0 or nil end
        if not settings.showPlayerBeneficialBuffs then return end
        if effectType ~= BUFF_EFFECT_TYPE_BUFF then return end
        if started and ending and ending - started >= LONG_BUFF_SECONDS then
            return settings.showLongPlayerBuffs and 2 or nil
        end
        return 3
    end

    for index = 1, GetNumBuffs(unit) do
        local name, started, ending, _, stacks, icon, _, effectType, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo(unit, index)
        local priority, isESOPlus, isRecall
        if isPlayerStrip then
            isESOPlus = abilityId == ESO_PLUS_BUFF or icon == ESO_PLUS_ICON
            isRecall = abilityId == RECALL_BUFF or icon == RECALL_ICON and name == recallName
            priority = PlayerEffectPriority(effectType, started, ending, mundus[index], isESOPlus, isRecall)
        elseif targetDebuffs then
            if effectType == BUFF_EFFECT_TYPE_DEBUFF then priority = castByPlayer and 0 or 1 end
        elseif effectType == BUFF_EFFECT_TYPE_BUFF then
            priority = 3
        end
        if priority then
            local previousCount = count
            count = AddBuff(effects, count, name, started, ending, stacks, icon, priority, now, showPermanent)
            if count > previousCount then
                local effect = effects[count]
                effect.abilityId, effect.castByPlayer = abilityId, castByPlayer
                effect.harmful = targetDebuffs or priority == 0
                effect.boon = isPlayerStrip and mundus[index] == true or false
                hasESOPlus = hasESOPlus or isESOPlus
                if isRecall then recallIndex = count end
            end
        end
    end

    if isPlayerStrip then
        if settings.showPlayerBeneficialBuffs and settings.showMundusBuffs and IsPlayerActivated() and not next(mundus) then
            count = AddBuff(effects, count, "No Mundus Boon", 0, 0, 0, hud.boons.warningIcon, 1, now, true)
            effects[count].boon, effects[count].missingBoon = true, true
        end
        if settings.showArtificialPlayerEffects then
            local effectId = GetNextActiveArtificialEffectId()
            while effectId do
                local name, icon, effectType, _, started, ending = GetArtificialEffectInfo(effectId)
                local isESOPlus = name == plusName or icon == ESO_PLUS_ICON
                local isRecall = icon == RECALL_ICON and name == recallName
                local priority = PlayerEffectPriority(effectType, started, ending, false, isESOPlus, isRecall)
                if priority then
                    local previousCount = count
                    count = AddBuff(effects, count, name, started, ending, 0, icon, math.min(priority, 2), now, showPermanent)
                    if count > previousCount then
                        effects[count].artificialId = effectId
                        effects[count].harmful = priority == 0
                        hasESOPlus = hasESOPlus or isESOPlus
                        if isRecall then recallIndex = count end
                    end
                end
                effectId = GetNextActiveArtificialEffectId(effectId)
            end
        end
        if settings.showPlayerBeneficialBuffs and settings.showESOPlusBuff and showPermanent
            and not hasESOPlus and IsESOPlusSubscriber() then
            local previousCount = count
            count = AddBuff(effects, count, plusName, 0, 0, 0, ESO_PLUS_ICON, 1, now, showPermanent)
            if count > previousCount then effects[count].abilityId = ESO_PLUS_BUFF end
        end
        local recallMS = settings.showRecallBuff and GetRecallCooldown()
        if recallMS and recallMS > 0 then
            local ending = now + recallMS / 1000
            if recallIndex then
                effects[recallIndex].ends, effects[recallIndex].priority = ending, 1
                effects[recallIndex].recallCooldown = true
            else
                local previousCount = count
                count = AddBuff(effects, count, "Recall cooldown", now, ending, 0, RECALL_ICON, 1, now, showPermanent)
                if count > previousCount then effects[count].recallCooldown = true end
            end
        end
    end
    for index = #effects, count + 1, -1 do effects[index] = nil end
    local order = isPlayerStrip and settings.playerBuffOrder
    if order == "expiry" then
        table.sort(effects, function(left, right)
            if left.boon ~= right.boon or left.ends == right.ends then return BuffOrder(left, right) end
            return left.ends < right.ends
        end)
    elseif order == "name" then
        for _, effect in ipairs(effects) do effect.sortName = zo_strlower(effect.name) end
        table.sort(effects, function(left, right)
            if left.boon ~= right.boon or left.sortName == right.sortName then return BuffOrder(left, right) end
            return left.sortName < right.sortName
        end)
    else
        table.sort(effects, BuffOrder)
    end
    return count
end

function playerLayout:GamePanelValue(key, combatKey)
    local editor = self.editor
    return self.mode.Mix(editor:ProfileValue(false, key), editor:ProfileValue(true, combatKey or key, key), self.mode.progress)
end

function playerLayout:BuffBarWidth(strip, columns, shown, alignment, step)
    local intervals = math.min(shown, columns) - 1
    if intervals < 0 then
        strip.visibleWidth, strip.widthFit = strip.width, 1
        return step, strip.width
    end
    local widthScale = self:IsMode() and self:GamePanelValue("geurtsyBuffWidthPercent") / 100 or 1
    local requestedWidth = (strip.size + intervals * step) * widthScale
    local horizontalStep = intervals > 0 and math.max(strip.size, (requestedWidth - strip.size) / intervals) or step
    local rowWidth = strip.size + intervals * horizontalStep
    local anchorWidth = math.max(strip.width, rowWidth)
    strip.visibleWidth = alignment == "center" and rowWidth or anchorWidth
    strip.widthFit = math.min(1, requestedWidth / rowWidth)
    return horizontalStep, anchorWidth
end

function playerLayout:PositionBuffSlots(strip, shown, columns, alignment, step, horizontalStep, anchorWidth)
    local stripOffset = (strip.width - anchorWidth) / 2
    for index = 1, shown do
        local row = math.floor((index - 1) / columns)
        local inRow = math.min(columns, shown - row * columns)
        local freeWidth = anchorWidth - strip.size - (inRow - 1) * horizontalStep
        local firstX = alignment == "right" and freeWidth or (alignment == "center" and freeWidth / 2 or 0)
        local x = stripOffset + firstX + ((index - 1) % columns) * horizontalStep
        AnchorControl(strip.slots[index].cell, TOPLEFT, strip.control, x, row * step)
    end
end

local function UpdateBuffs(strip, unit, now, visible, isPlayerStrip)
    if not visible then
        if strip.visible ~= false then strip.control:SetHidden(true) end
        strip.visible, strip.height = false, 0
        return
    end
    local effects = strip.effects
    local targetDebuffs = strip.targetDebuffs
    local count
    if targetDebuffs and not unit then
        -- Expire timers from the cached list without reading the reticle's new unit.
        for index = #effects, 1, -1 do
            if effects[index].ends <= now then table.remove(effects, index) end
        end
        count = #effects
    else
        count = ReadBuffs(effects, unit, now, isPlayerStrip, targetDebuffs)
    end
    local feature = targetDebuffs and "target-debuffs" or (isPlayerStrip and "player-buffs" or "group-buffs")
    playerLayout.trace.Sample(feature, "count", count, "player-strip", isPlayerStrip)

    local columns = isPlayerStrip and settings.playerBuffColumns or strip.columns
    local limit = isPlayerStrip and columns * settings.playerBuffRows or #strip.slots
    local alignment = isPlayerStrip and settings.playerBuffAlignment or "left"
    local showOverflow = not isPlayerStrip or settings.showPlayerBuffOverflow
    local showTimers, showStacks = settings.showGroupBuffTimers, settings.showGroupBuffStacks
    if isPlayerStrip then showTimers, showStacks = settings.showBuffTimers, settings.showBuffStacks end
    local step = strip.size + BUFF_GAP
    if targetDebuffs then
        columns = math.max(1, math.min(columns, math.floor((strip.width + BUFF_GAP) / step)))
        limit = math.min(columns, settings.targetDebuffLimit)
        showTimers, showStacks = settings.targetDebuffTimers, settings.targetDebuffStacks
        showOverflow = settings.targetDebuffOverflow
        if settings.targetDebuffSource == "mine" then
            local personal = strip.personalEffects or {}
            local size = 0
            for _, effect in ipairs(effects) do
                if effect.castByPlayer then
                    size = size + 1
                    personal[size] = effect
                end
            end
            for index = #personal, size + 1, -1 do personal[index] = nil end
            strip.personalEffects = personal
            effects, count = personal, size
        end
    end
    local shown = math.min(count, limit, #strip.slots)
    local height = shown > 0 and math.ceil(shown / columns) * step - BUFF_GAP or 0
    local horizontalStep, anchorWidth = step, strip.width
    if isPlayerStrip then
        horizontalStep, anchorWidth = playerLayout:BuffBarWidth(strip, columns, shown, alignment, step)
        local row = strip.rowLayout or {}
        row.shown, row.columns, row.alignment, row.step = shown, columns, alignment, step
        row.naturalStep, row.naturalWidth, row.expandedWidth = horizontalStep, anchorWidth, nil
        strip.rowLayout = row
    end
    playerLayout:PositionBuffSlots(strip, shown, columns, alignment, step, horizontalStep, anchorWidth)
    if strip.height ~= height then strip.control:SetHeight(math.max(1, height)) end
    strip.height = height
    local hasEffects = shown > 0
    if strip.visible ~= hasEffects then strip.control:SetHidden(not hasEffects) end
    strip.visible = hasEffects
    for index, slot in ipairs(strip.slots) do
        local effect = index <= shown and effects[index] or nil
        local shownSlot = effect ~= nil
        if slot.shown ~= shownSlot then slot.frame:SetHidden(not shownSlot) end
        slot.shown = shownSlot
        slot.frame.tooltip = effect and effect.name or nil
        slot.effect = effect
        if effect then
            local overflow = showOverflow and index == shown and count > shown and not effect.boon or false
            if slot.overflow ~= overflow then slot.icon:SetHidden(overflow) end
            slot.overflow = overflow
            local text, color, fontSize = "", COLORS.text, strip.size < 29 and 10 or 12
            local border = COLORS.border
            if overflow then
                slot.effect = nil
                slot.stacks:SetText("")
                local names = {}
                for extra = index, count do
                    local item = effects[extra]
                    names[#names + 1] = item.harmful and "Debuff: " .. item.name or item.name
                end
                text = "+" .. #names
                slot.frame.tooltip = table.concat(names, "\n")
            else
                SetIconTexture(slot, effect.icon)
                local hasTimer = showTimers and effect.ends < math.huge
                local stacks = showStacks and (effect.stacks or 0) > 1 and tostring(effect.stacks) or ""
                text = stacks
                if hasTimer then
                    local remaining = math.ceil(effect.ends - now)
                    if isPlayerStrip and settings.playerBuffTimeFormat == "clock" and remaining >= 60 and remaining < 3600 then
                        text = string.format("%d:%02d", math.floor(remaining / 60), remaining % 60)
                        fontSize = #text > 4 and 8 or 9
                    else
                        text = FormatBuffTime(remaining)
                    end
                    if isPlayerStrip and remaining <= settings.playerBuffExpiryWarning then color = COLORS.cooldownText end
                end
                if effect.missingBoon then border = COLORS.gold end
                if effect.harmful then border = COLORS.red end
                slot.stacks:SetText(hasTimer and stacks or "")
            end
            slot.text:SetText(text)
            if isPlayerStrip then
                local bounds = controlLayout[slot.text]
                if bounds.fontSize ~= fontSize then
                    bounds.fontSize = fontSize
                    SetFontForWidth(slot.text, bounds.font, fontSize, bounds.layout.widthRatio)
                end
                if themedControls[slot.text] ~= color then SetThemedColor(slot.text, color) end
            end
            if (isPlayerStrip or targetDebuffs) and themedBackdrops[slot.backdrop].edge ~= border then
                themedBackdrops[slot.backdrop].edge = border
                slot.backdrop:SetEdgeColor(unpack(ThemeColor(border)))
            end
        end
    end
end

local function CreateSkillCounter(parent, width, height, x, y, color)
    local background = Backdrop(parent, width, height, x, y, COLORS.counterBackground, COLORS.border)
    background:SetDrawLayer(DL_OVERLAY)
    background:SetDrawLevel(0)
    background:SetMouseEnabled(false)
    background:SetHidden(true)
    local label = Label(parent, width - 2, height, x + 1, y, height, color, TEXT_ALIGN_CENTER, true)
    label:SetDrawLayer(DL_TEXT)
    label:SetDrawLevel(3)
    label:SetMouseEnabled(false)
    label:SetHidden(true)
    return { background = background, label = label, baseWidth = width }
end

local function SetSkillCounter(counter, text, reservedWidth)
    local label = counter.label
    local bounds = controlLayout[label]
    local widthRatio = bounds.layout.widthRatio
    local width = counter.baseWidth - reservedWidth
    local widthChanged = bounds.width ~= width - 2
    if not widthChanged and counter.text == text and counter.widthRatio == widthRatio and
        (text == "" or counter.font == label:GetFont()) then return end
    if widthChanged then
        local backgroundBounds = controlLayout[counter.background]
        backgroundBounds.width, bounds.width = width, width - 2
        ResizeControlWidth(counter.background, backgroundBounds)
        ResizeControlWidth(label, bounds)
    end
    counter.text, counter.widthRatio = text, widthRatio
    counter.background:SetHidden(text == "")
    label:SetHidden(text == "")
    label:SetText(text)
    if text == "" then return end

    local fontSize = SetFontForWidth(label, bounds.font, bounds.fontSize, widthRatio)
    local textWidth = label:GetStringWidth(text)
    local availableWidth = bounds.width * widthRatio
    if textWidth > availableWidth then
        label:SetFont(string.format(bounds.font, math.max(1, math.floor(fontSize * availableWidth / textWidth))))
    end
    counter.font = label:GetFont()
end

local function CreateSkillDurationBar(frame, size)
    local width, inset = settings.skillDurationBarWidth, SKILL_DURATION_BAR_INSET
    local height = size - 2 * inset
    local track = Backdrop(frame, width, height, size - width, inset, COLORS.counterBackground, COLORS.border)
    track:SetEdgeTexture("", 8, 1, 1, 0)
    track:SetInsets(1, 1, 1, 1)
    track:SetDrawLayer(DL_OVERLAY)
    track:SetDrawLevel(1)
    track:SetMouseEnabled(false)
    track:SetHidden(true)

    local fill = Control(track, CT_TEXTURE, width - 2, height - 2, 1, 1)
    AnchorControl(fill, BOTTOMLEFT, track, 1, -1)
    fill:SetTexture(ATTRIBUTE_TEXTURE)
    fill:SetTextureCoords(0.375, 0.625, 0.52, 0.69)
    fill:SetDrawLayer(DL_OVERLAY)
    fill:SetDrawLevel(2)
    fill:SetMouseEnabled(false)
    return { track = track, fill = fill, height = height - 2, fillHeight = height - 2, visible = false }
end

local function SetSkillDurationBar(bar, ratio)
    local visible = ratio > 0
    if bar.visible ~= visible then
        bar.track:SetHidden(not visible)
        bar.visible = visible
    end
    if visible then
        local height = math.max(1, bar.height * ratio)
        if bar.fillHeight ~= height then
            bar.fill:SetHeight(height)
            bar.fillHeight = height
        end
    end
end

local function UpdateSkillTimers(slot, durationText, cooldownText, ratio, warning)
    local reservedWidth = ratio > 0 and settings.skillDurationBarWidth - 1 or 0
    SetSkillCounter(slot.duration, durationText, reservedWidth)
    if slot.cooldown then SetSkillCounter(slot.cooldown, cooldownText, reservedWidth) end
    SetSkillDurationBar(slot.durationBar, ratio)
    local counterColor = warning and COLORS.cooldownText or COLORS.durationText
    if themedControls[slot.duration.label] ~= counterColor then SetThemedColor(slot.duration.label, counterColor) end
    local bar = slot.durationBar
    local color = settings.skillDurationBarColor
    if warning then
        if not bar.warning then bar.fill:SetColor(unpack(COLORS.cooldownText)) end
    elseif bar.warning then
        bar.fill:SetColor(color.r, color.g, color.b, 1)
    end
    bar.warning = warning
end

function skillMotion.CounterText(remaining, suffix)
    if settings.skillTimerTenths and remaining < 3000 then
        return string.format("%.1f", math.ceil(remaining / 100) / 10) .. suffix
    end
    return tostring(math.ceil(remaining / 1000)) .. suffix
end

local function ApplySkillDurationBarAppearance(bar)
    local width = settings.skillDurationBarWidth
    local trackBounds = controlLayout[bar.track]
    if trackBounds.width ~= width then
        -- Grow inward so the track's outer edge stays clear of the next ability.
        trackBounds.x = trackBounds.x + trackBounds.width - width
        trackBounds.width = width
        ResizeControlWidth(bar.track, trackBounds)
        local fillBounds = controlLayout[bar.fill]
        fillBounds.width = width - 2
        ResizeControlWidth(bar.fill, fillBounds)
    end
    local color = settings.skillDurationBarColor
    bar.fill:SetColor(color.r, color.g, color.b, 1)
    bar.warning = false
end

local function CreateSkillTile(row, x, size, border)
    local slot = CreateIcon(row, size, x, 0, border, true)
    slot.baseBorder = border
    local counterHeight = size == ACTIVE_SLOT_SIZE and 18 or 15
    slot.duration = CreateSkillCounter(slot.frame, size - 4, counterHeight, 2, 1, COLORS.durationText)
    slot.durationBar = CreateSkillDurationBar(slot.frame, size)
    return slot, counterHeight
end

local function SkillRowWidth(size)
    -- The extra space before the ultimate is one more slot gap.
    return SKILL_SLOTS * (size + SKILL_SLOT_GAP)
end

local function CreateSkillRow(parent, size)
    local width = SkillRowWidth(size)
    local height = size + SKILL_KEY_HEIGHT
    local row = Control(parent, CT_CONTROL, width, height, 0, 0)
    local slots = {}
    for index = 1, SKILL_SLOTS do
        local ultimate = index == SKILL_SLOTS
        local x = (index - 1) * (size + SKILL_SLOT_GAP) + (ultimate and SKILL_SLOT_GAP or 0)
        local slot, counterHeight = CreateSkillTile(row, x, size, ultimate and COLORS.gold or COLORS.border)
        slot.tooltipSetting = "skillTooltips"
        slot.actionSlot = ultimate and ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 or ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + index
        slot.cooldown = CreateSkillCounter(slot.frame, size - 4, counterHeight, 2, size - counterHeight - 1, COLORS.cooldownText)
        slot.key = Label(row, size + 4, SKILL_KEY_HEIGHT, x - 2, size, 11, COLORS.text, TEXT_ALIGN_CENTER, true, true)
        ZO_Keybindings_RegisterLabelForBindingUpdate(slot.key, "ACTION_BUTTON_" .. slot.actionSlot, false,
            "GAMEPAD_ACTION_BUTTON_" .. slot.actionSlot, nil, nil, nil, 100)
        slots[index] = slot
    end
    return { control = row, slots = slots, width = width, height = height, iconSize = size }
end

local function ReadSlotCooldown(index, category, includeGlobal)
    local remaining, _, isGlobal = GetSlotCooldownInfo(index, category)
    return remaining > 100 and (includeGlobal or not isGlobal) and remaining or 0
end

local function SetSkillPressed(slot, pressed)
    if slot.pressed == pressed then return end
    slot.pressed = pressed
    local iconSize = controlLayout[slot.icon].width
    if pressed then
        slot.icon:SetDimensions(iconSize - 4, iconSize - 4)
        AnchorControl(slot.icon, CENTER, slot.art, 0, 1)
        slot.bevel:SetTextureCoords(0.5, 0, 0.5, 0)
    else
        slot.icon:SetDimensions(iconSize, iconSize)
        AnchorControl(slot.icon, TOPLEFT, slot.art, 2, 2)
        slot.bevel:SetTextureCoords(0, 0.5, 0, 0.5)
    end
end

local function ClearSkillPress(slot)
    slot.press = nil
    SetSkillPressed(slot, false)
end

local function ClearSkillPresses()
    for _, slot in ipairs(skillBars.active.slots) do
        if slot.press then ClearSkillPress(slot) end
    end
end

local function OnSkillPressed(actionSlot, hotbarCategory)
    if not ticking or not playerLayout:AbilitiesVisible() then return end
    local activeCategory = GetActiveHotbarCategory()
    if hotbarCategory and hotbarCategory ~= activeCategory then return end
    for _, slot in ipairs(skillBars.active.slots) do
        if slot.actionSlot == actionSlot and IsSlotUsed(actionSlot, activeCategory) then
            playerLayout.trace.Sample("skill-press", actionSlot, activeCategory)
            local press = { category = activeCategory, actionId = GetSlotBoundId(actionSlot, activeCategory) }
            slot.press = press
            SetSkillPressed(slot, slot.category == activeCategory)
            zo_callLater(function()
                if slot.press == press then ClearSkillPress(slot) end
            end, SKILL_PRESS_MS)
            return
        end
    end
end

function skillMotion.ScaleAt(state, now)
    if not settings.animateSkillTiles or not state or not state.started then return 1, false end
    local elapsed = math.max(0, now - state.started)
    if state.active then
        local progress = math.min(1, elapsed / skillMotion.shrinkSeconds)
        return state.from + (settings.skillActiveIconScale / 100 - state.from) * alertResize.Ease(progress), progress < 1
    end
    local progress = elapsed / settings.skillExpiryPulseSeconds
    local ramp, peak = 0.3, settings.skillExpiryIconScale / 100
    if progress < ramp then
        return state.from + (peak - state.from) * alertResize.Ease(progress / ramp), true
    elseif progress < 1 - ramp then
        return peak, true
    elseif progress < 1 then
        return 1 + (peak - 1) * alertResize.Ease((1 - progress) / ramp), true
    end
    return 1, false
end

function skillMotion.Observe(state, active, now)
    if state.active ~= active then
        if active or (state.seen and now - state.seen <= 0.5) then
            state.from = skillMotion.ScaleAt(state, now)
            state.started = now
        else
            state.started = nil
        end
        state.active = active
    end
    state.seen = now
end

function skillMotion.SetScale(slot, scale)
    local bounds = controlLayout[slot.frame]
    if (bounds.motionScale or 1) == scale then return false end
    bounds.motionScale = scale
    slot.frame:SetScale(math.min(1, bounds.layout.widthRatio) * scale)
    return true
end

function skillMotion.PositionTiles(row)
    local size, widthRatio = row.iconSize, playerLayout.widthRatio
    local isMatrix = activePalette == THEMES.matrix
    local gap = SKILL_SLOT_GAP + (isMatrix and ACTIVE_SLOT_SIZE - size or 0)
    local maxScale = 1
    for _, slot in ipairs(row.slots) do
        maxScale = math.max(maxScale, controlLayout[slot.frame].motionScale or 1)
    end
    local squareScale = math.min(1, widthRatio)
    local yPadding = math.max(0, size * (squareScale * maxScale - 1) / 2)
    local x = 0
    local firstCenter, step
    if row.frameContentWidth then
        local firstScale = controlLayout[row.slots[1].frame].motionScale or 1
        local lastScale = controlLayout[row.slots[SKILL_SLOTS].frame].motionScale or 1
        local iconWidth = size * squareScale / widthRatio
        firstCenter = iconWidth * firstScale / 2
        local lastCenter = row.frameContentWidth - iconWidth * lastScale / 2
        step = (lastCenter - firstCenter) / (SKILL_SLOTS - 1)
    end
    for index, slot in ipairs(row.slots) do
        if index == SKILL_SLOTS then x = x + SKILL_SLOT_GAP end
        local scale = controlLayout[slot.frame].motionScale or 1
        local xPadding = math.max(0, size * (squareScale * scale / widthRatio - 1) / 2)
        local slotX = firstCenter and firstCenter + (index - 1) * step - size / 2 or x + xPadding
        AnchorControl(slot.cell, TOPLEFT, row.control, slotX, yPadding)
        AnchorControl(slot.key, TOPLEFT, row.control, slotX - 2, size + 2 * yPadding)
        x = x + size + 2 * xPadding + gap
    end
    row.width = x - gap
    row.height = size + row.keyHeight + 2 * yPadding
    SetLayoutWidth(row.control, row.frameContentWidth or row.width)
    row.control:SetHeight(row.height)
    row.layoutKeyHeight, row.layoutWidthRatio, row.layoutMatrix = row.keyHeight, widthRatio, isMatrix
end

function skillMotion.AdvanceRow(row, now)
    local changed = row.keyHeight ~= row.layoutKeyHeight or playerLayout.widthRatio ~= row.layoutWidthRatio
        or row.layoutMatrix ~= (activePalette == THEMES.matrix)
    local moving = false
    for _, slot in ipairs(row.slots) do
        local scale, animating = skillMotion.ScaleAt(slot.motion, now)
        if skillMotion.SetScale(slot, scale) then changed = true end
        moving = moving or animating
    end
    row.animating = moving
    if changed then skillMotion.PositionTiles(row) end
    return changed
end

function skillMotion.IsWeaponBar(category)
    return skillMotion.weaponColors[category] ~= nil
end

function skillMotion.SetBackdropColors(backdrop, center, edge)
    local colors = themedBackdrops[backdrop]
    if colors.center == center and colors.edge == edge then return end
    colors.center, colors.edge = center, edge
    matrix.PaintPanel(backdrop, ThemeColor(center), ThemeColor(edge))
end

function skillMotion.BlendColor(from, to, fraction)
    local color = {}
    for channel = 1, 4 do
        color[channel] = from[channel] + (to[channel] - from[channel]) * fraction
    end
    return color
end

function matrix.PulsePanel(backdrop, elapsed, beats, grow)
    local cycle = math.max(0, elapsed) / 0.30
    local running = cycle < beats
    local strength = 0
    if running then
        local beat = math.floor(cycle)
        strength = math.sin(math.pi * (cycle - beat)) ^ 2 * (1 - 0.18 * beat)
    end

    if grow then backdrop:SetScale(1 + (matrix.panelPulseScale - 1) * strength) end
    local colors = themedBackdrops[backdrop]
    local glow = ThemeColor(activePalette == THEMES.matrix and COLORS.gold or COLORS.primaryWeaponEdge)
    local fill = skillMotion.BlendColor(ThemeColor(colors.center), glow, 0.07 * strength)
    local edge = skillMotion.BlendColor(ThemeColor(colors.edge), glow, 0.82 * strength)
    matrix.PaintPanel(backdrop, fill, edge)
    return running
end

function skillMotion.SetWeaponBackdrop(backdrop, bevel, previous, category, defaultBorder, now)
    local palette = skillMotion.weaponColors[category]
    if palette and skillMotion.IsWeaponBar(previous) then
        local current = themedBackdrops[backdrop]
        skillMotion.weaponFades[backdrop] = {
            fromBackground = current.center, fromEdge = current.edge,
            target = palette, bevel = bevel, started = now,
        }
        return
    end

    skillMotion.weaponFades[backdrop] = nil
    skillMotion.SetBackdropColors(backdrop, palette and palette.background or COLORS.panel,
        palette and palette.edge or defaultBorder)
    if bevel then SetThemedColor(bevel, palette and palette.edge or COLORS.bevel) end
end

function skillMotion.AdvanceWeaponFades(now)
    for backdrop, fade in pairs(skillMotion.weaponFades) do
        local progress = Clamp((now - fade.started) / skillMotion.weaponFadeSeconds, 0, 1)
        local background, edge = fade.target.background, fade.target.edge
        if progress < 1 then
            local fraction = alertResize.Ease(progress)
            background = skillMotion.BlendColor(ThemeColor(fade.fromBackground), ThemeColor(background), fraction)
            edge = skillMotion.BlendColor(ThemeColor(fade.fromEdge), ThemeColor(edge), fraction)
        else
            skillMotion.weaponFades[backdrop] = nil
        end
        skillMotion.SetBackdropColors(backdrop, background, edge)
        if fade.bevel then SetThemedColor(fade.bevel, edge) end
    end
end

function skillMotion.PositionFloatLane()
    local lane = skillMotion.floats.lane
    lane:ClearAnchors()
    if settings.skillExpiryAlertPosition == "top" then
        lane:SetAnchor(TOP, root, TOP, 0, 56)
    else
        lane:SetAnchor(BOTTOM, playerWindow, TOP, 0, -12)
    end
end

function skillMotion.CreateFloatLane()
    local floats = skillMotion.floats
    floats.lane = Control(root, CT_CONTROL, floats.width, 1, 0, 0)
    floats.lane:SetMouseEnabled(false)
    skillMotion.PositionFloatLane()
end

function skillMotion.CreateFloat()
    local floats = skillMotion.floats
    local frame = Control(floats.lane, CT_CONTROL, floats.width, floats.height, 0, 0)
    frame:SetMouseEnabled(false)
    local background = Backdrop(frame, floats.width, floats.height, 0, 0, COLORS.panel, COLORS.border)
    local art = Control(frame, CT_CONTROL, 34, 34, 7, 8)
    local icon = Control(art, CT_TEXTURE, 32, 32, 1, 1)
    SetThemedColor(hud.settingsMenu.BevelButton(art, ADDON), COLORS.bevel)
    local keyBadge = Backdrop(frame, 76, 27, floats.width - 83, 4, COLORS.floatHotkeyBackground, COLORS.border)
    keyBadge:SetDrawLayer(DL_CONTROLS)
    local key = Label(keyBadge, 62, 27, 7, 0, 22, COLORS.floatHotkey, TEXT_ALIGN_CENTER, true)
    key:SetDrawLayer(DL_TEXT)
    return {
        frame = frame, background = background, icon = icon, key = key, keyBadge = keyBadge,
        name = Label(frame, floats.width - 137, 23, 49, 5, 14, COLORS.text, nil, true),
        status = Label(frame, floats.width - 56, 15, 49, 32, 11, COLORS.text),
    }
end

function skillMotion.StopFloats()
    local floats = skillMotion.floats
    if not floats.running then return end
    for _, card in ipairs(floats.cards) do
        card.started = nil
        card.frame:SetHidden(true)
    end
    floats.pending = {}
    floats.running = false
    EVENT_MANAGER:UnregisterForUpdate(floats.updateName)
end

function skillMotion.AdvanceFloats()
    if not playerLayout:ShowsForCombat(settings.skillExpiryCombatVisibility) then
        skillMotion.StopFloats()
        return
    end
    local floats = skillMotion.floats
    local now = GetFrameTimeSeconds()
    local showOnTop = settings.skillExpiryAlertPosition == "top"
    local direction = showOnTop and 1 or -1
    local anchor = showOnTop and TOP or BOTTOM
    local showing = false
    local visibleLimit, lifetime = settings.skillExpiryAlertLimit, settings.skillExpiryAlertSeconds
    for index = visibleLimit + 1, #floats.cards do
        local card = floats.cards[index]
        card.started = nil
        card.frame:SetHidden(true)
    end
    for index = 1, visibleLimit do
        local card = floats.cards[index]
        if card and card.started and now - card.started >= lifetime then
            card.started = nil
            card.frame:SetHidden(true)
        end
        if (not card or not card.started) and #floats.pending > 0 then
            if not card then
                card = skillMotion.CreateFloat()
                floats.cards[index] = card
            end
            local notice = table.remove(floats.pending, 1)
            local palette = skillMotion.weaponColors[notice.category]
            skillMotion.SetBackdropColors(card.background, palette.background, palette.edge)
            skillMotion.SetBackdropColors(card.keyBadge, COLORS.floatHotkeyBackground, palette.edge)
            card.name:SetText(notice.name)
            local badgeWidth = 0
            card.keyBadge:SetHidden(not settings.showSkillAlertHotkey)
            if settings.showSkillAlertHotkey then
                card.key:SetText(notice.key)
                card.key:SetFont(string.format(BOLD, 22))
                local textWidth = card.key:GetStringWidth(notice.key)
                badgeWidth = Clamp(math.ceil(textWidth) + 14, 76, 152)
                local keyWidth = badgeWidth - 14
                if textWidth > keyWidth then
                    card.key:SetFont(string.format(BOLD, math.max(1, math.floor(22 * keyWidth / textWidth))))
                end
                card.keyBadge:SetWidth(badgeWidth)
                AnchorControl(card.keyBadge, TOPLEFT, card.frame, floats.width - badgeWidth - 7, 4)
                card.key:SetWidth(keyWidth)
            end
            card.name:SetWidth(floats.width - badgeWidth - 61)
            local duration = settings.showSkillAlertElapsed and notice.duration and notice.duration > 0
                and math.ceil(notice.duration / 1000) .. "s effect ended" or "Effect ended"
            card.status:SetText(notice.bar .. "  ·  " .. duration)
            SetThemedColor(card.status, notice.active and COLORS.gold or COLORS.muted)
            card.icon:SetTexture(notice.icon)
            card.abilityId, card.endedAt, card.started = notice.abilityId, notice.endedAt, now
            card.frame:SetHidden(false)
        end
        if card and card.started then
            local age = now - card.started
            local enter = alertResize.Ease(Clamp(age / math.min(0.24, lifetime / 3), 0, 1))
            local exitTime = math.min(0.42, lifetime / 3)
            local leave = alertResize.Ease(Clamp((age - (lifetime - exitTime)) / exitTime, 0, 1))
            local offset = (index - 1) * (floats.height + 12)
            AnchorControl(card.frame, anchor, floats.lane, 18 * (1 - enter), direction * (offset + 10 * leave))
            card.frame:SetAlpha(enter * (1 - leave) * settings.opacity / 100)
            showing = true
        end
    end
    if not showing then skillMotion.StopFloats() end
end

function skillMotion.FindActionTile(actionSlot)
    for _, tile in ipairs(skillBars.active.slots) do
        if tile.actionSlot == actionSlot then return tile end
    end
end

function skillMotion.RememberCast(actionSlot)
    if not ticking or not settings.showSkillExpiryAlerts then return end
    local category = GetActiveHotbarCategory()
    if not skillMotion.IsWeaponBar(category) or not skillMotion.FindActionTile(actionSlot) then return end
    local abilityId = GetSlotBoundId(actionSlot, category)
    if abilityId and abilityId > 0 then
        skillMotion.floats.sources[abilityId] = { category = category, slot = actionSlot }
    end
end

function skillMotion.FloatExpiry(category, actionSlot, state, now, activeBar)
    if not playerLayout:ShowsForCombat(settings.skillExpiryCombatVisibility) then return end
    local floats = skillMotion.floats
    local source = floats.sources[state.actionId]
    local duration = state.duration
    if source and GetSlotBoundId(source.slot, source.category) == state.actionId then
        local castSlots = skillMotion.states[source.category]
        local castState = castSlots and castSlots[source.slot]
        if castState and castState.active and castState.actionId == state.actionId then
            -- An ability on both bars can report different timers. Follow the bar that cast it.
            if (source.category ~= category or source.slot ~= actionSlot)
                and (GetActionSlotEffectTimeRemaining(source.slot, source.category) or 0) > 0 then return end
            duration = castState.duration or duration
        end
        category, actionSlot = source.category, source.slot
    end
    local active = category == activeBar
    local scope = settings.skillExpiryAlertScope
    if (scope == "active" and not active) or (scope == "inactive" and active) then return end
    playerLayout.trace.Sample("skill-expiry-alert", actionSlot, category)
    for _, card in ipairs(floats.cards) do
        if card.started and card.abilityId == state.actionId and now - card.endedAt < 0.3 then return end
    end
    for _, notice in ipairs(floats.pending) do
        if notice.abilityId == state.actionId and now - notice.endedAt < 0.3 then return end
    end
    local weaponNumber = category == HOTBAR_CATEGORY_PRIMARY and "1" or "2"
    local bar = (active and "Active bar" or "Inactive bar") .. " (" .. weaponNumber .. ")"
    local tile = skillMotion.FindActionTile(actionSlot)
    local key = tile and tile.key:GetText()
    local name = GetSlotName(actionSlot, category)
    floats.pending[#floats.pending + 1] = {
        abilityId = state.actionId, endedAt = now, active = active, category = category,
        name = name and name ~= "" and name or "Ability", key = key and key ~= "" and key or "Unbound",
        bar = bar, duration = duration, icon = GetSlotTexture(actionSlot, category),
    }
    skillMotion.AdvanceFloats()
    if not floats.running then
        floats.running = true
        EVENT_MANAGER:RegisterForUpdate(floats.updateName, 0, skillMotion.AdvanceFloats)
    end
end

function skillMotion.TrackSlot(category, actionSlot, now, activeBar, fromEffectEvent)
    local states = skillMotion.states[category]
    if not states then
        states = {}
        skillMotion.states[category] = states
    end
    if not IsSlotUsed(actionSlot, category) then
        states[actionSlot] = nil
        return false, nil, 0, 0, nil
    end
    local actionId = GetSlotBoundId(actionSlot, category)
    local state = states[actionSlot]
    if not state or state.actionId ~= actionId then
        state = { actionId = actionId, active = false }
        states[actionSlot] = state
    end
    local remaining = GetActionSlotEffectTimeRemaining(actionSlot, category) or 0
    local duration = 0
    if remaining > 0 then
        if settings.showSkillDurationBars or settings.showSkillExpiryAlerts then
            duration = GetActionSlotEffectDuration(actionSlot, category) or 0
        end
        if not state.active then state.duration = nil end
        if duration <= 0 then duration = math.max(state.duration or 0, remaining) end
        state.duration = duration
    elseif settings.showSkillExpiryAlerts and skillMotion.IsWeaponBar(category) and actionId and actionId > 0
        and state.active and (fromEffectEvent or now - state.seen <= 0.5) then
        skillMotion.FloatExpiry(category, actionSlot, state, now, activeBar)
    end
    skillMotion.Observe(state, remaining > 0, now)
    return true, actionId, remaining, duration, state
end

function skillMotion.TrackHiddenBar(category, now, activeBar)
    for _, tile in ipairs(skillBars.active.slots) do
        skillMotion.TrackSlot(category, tile.actionSlot, now, activeBar)
    end
end

function skillMotion.OnEffectUpdate(_, category, actionSlot)
    if ticking and settings.showSkillExpiryAlerts and skillMotion.IsWeaponBar(category) and skillMotion.FindActionTile(actionSlot) then
        skillMotion.TrackSlot(category, actionSlot, GetFrameTimeSeconds(), GetActiveHotbarCategory(), true)
    end
end

function skillMotion.ClearEffects()
    skillMotion.states = {}
    skillMotion.floats.sources = {}
    skillMotion.StopFloats()
end

function skillMotion.Reset()
    skillMotion.ClearEffects()
    skillMotion.AdvanceWeaponFades(math.huge)
    skillBars.active.animating, skillBars.back.animating = false, false
end

local function UpdateSkillRow(row, category, activeBar, keyHeight, now)
    local active = category == activeBar
    local barOpacity = active and 1 or settings.backBarOpacity / 100
    row.keyHeight = keyHeight
    for _, slot in ipairs(row.slots) do
        local actionSlot = slot.actionSlot
        local used, actionId, remaining, duration, state = skillMotion.TrackSlot(category, actionSlot, now, activeBar)
        if slot.press then
            if used and active and slot.press.category == category and slot.press.actionId == actionId then
                SetSkillPressed(slot, true)
            else
                ClearSkillPress(slot)
            end
        end
        slot.art:SetAlpha(remaining > 0 and settings.keepTimedBackBarBright and 1 or barOpacity)
        slot.icon:SetHidden(not used)
        slot.key:SetAlpha(used and keyHeight > 0 and barOpacity or 0)
        slot.frame.tooltip = nil
        if slot.category ~= category then
            skillMotion.SetWeaponBackdrop(slot.backdrop, slot.bevel, slot.category, category, slot.baseBorder, now)
        end
        slot.category = category
        slot.effectRemaining, slot.cooldownRemaining = remaining, 0
        local durationText, cooldownText, durationRatio, warning = "", "", 0, false
        if used then
            SetIconTexture(slot, GetSlotTexture(actionSlot, category))
            slot.frame.tooltip = GetSlotName(actionSlot, category)
            slot.cooldownRemaining = ReadSlotCooldown(actionSlot, category, settings.showSkillCooldowns and settings.showGlobalSkillCooldown)
            if remaining > 0 then
                if settings.showSkillDurations then durationText = skillMotion.CounterText(remaining, "s") end
                if settings.showSkillDurationBars then durationRatio = Ratio(remaining, duration) end
                warning = remaining <= settings.skillDurationWarningSeconds * 1000
            end
            if settings.showSkillCooldowns and slot.cooldownRemaining > 0 then
                cooldownText = skillMotion.CounterText(slot.cooldownRemaining, "")
            end
        end
        slot.motion = state
        UpdateSkillTimers(slot, durationText, cooldownText, durationRatio, warning)
    end
    skillMotion.AdvanceRow(row, now)
end

function hud.SelectQuickslot(index)
    if not ticking or not (settings.showQuickslots or playerLayout:IsMode())
        or not IsSlotUsed(index, QUICKSLOT_CATEGORY) then return end
    if GetCurrentQuickslot() ~= index then SetCurrentQuickslot(index) end
end

local function CreateQuickslots(parent)
    local smallSize, activeSize, gap = 40, 54, 4
    local quickWidth = QUICK_SLOTS * smallSize + (QUICK_SLOTS - 1) * gap
    local width = quickWidth + QUICK_GAP + activeSize
    local control = Control(parent, CT_CONTROL, width, activeSize, 0, 0)
    local slots = {}
    for index = 1, QUICK_SLOTS do
        local x = (index - 1) * (smallSize + gap)
        local slot = CreateIcon(control, smallSize, x, (activeSize - smallSize) / 2, COLORS.border)
        slot.tooltipSetting = "quickslotTooltips"
        slot.wheelSlot = index
        slot.key = Label(slot.frame, smallSize + gap, 13, -gap / 2, -5, 11, COLORS.text, TEXT_ALIGN_CENTER, true, true)
        local keyBackground = Backdrop(slot.frame, smallSize + gap, 13, -gap / 2, -5, COLORS.panel, COLORS.panel)
        keyBackground:SetAlpha(0.88)
        keyBackground:SetDrawLayer(DL_CONTROLS)
        slot.key:SetDrawLayer(DL_TEXT)
        slot.keyBackground = keyBackground
        matrix.AddButtonHover(slot.frame, function()
            return not settings.lockQuickslotAssignments or IsSlotUsed(index, QUICKSLOT_CATEGORY)
        end)
        slot.frame.geurtsHandlesRightClick = true
        slot.frame:SetHandler("OnMouseDown", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then slot.quickslotClick = true end
        end)
        slot.frame:SetHandler("OnMouseUp", function(_, button, upInside)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                local clicked = slot.quickslotClick
                slot.quickslotClick = false
                if not clicked then return end
            end
            if not upInside then return end
            local wheelSlot = slot.wheelSlot
            if button == MOUSE_BUTTON_INDEX_RIGHT or
                (button == MOUSE_BUTTON_INDEX_LEFT and not IsSlotUsed(wheelSlot, QUICKSLOT_CATEGORY)) then
                if settings.lockQuickslotAssignments then return end
                CloseHoveredTooltip()
                hoveredSlot = nil
                hud.quickslotPicker:Open(wheelSlot, QUICKSLOT_BINDING_PREFIX .. wheelSlot)
            elseif button == MOUSE_BUTTON_INDEX_LEFT then
                hud.SelectQuickslot(wheelSlot)
            end
        end)
        slots[index] = slot
    end
    hud.quickslotDrag:Attach(control, slots, function()
        CloseHoveredTooltip()
        hoveredSlot = nil
        hud.quickslotPicker:Close()
    end, function() return not settings.lockQuickslotAssignments and settings.allowQuickslotDrag end)
    local active = CreateIcon(control, activeSize, quickWidth + QUICK_GAP, 0, COLORS.gold)
    active.tooltipSetting = "quickslotTooltips"
    active.key = Label(active.frame, activeSize - 5, 17, 3, 1, 14, COLORS.text, nil, true, true)
    active.key:SetDrawLayer(DL_TEXT)
    matrix.AddButtonHover(active.frame, function()
        local wheelSlot = GetCurrentQuickslot()
        return not settings.lockQuickslotAssignments and wheelSlot and wheelSlot > 0 or false
    end)
    active.frame.geurtsHandlesRightClick = true
    active.frame:SetHandler("OnMouseUp", function(_, button, upInside)
        local wheelSlot = GetCurrentQuickslot()
        if not settings.lockQuickslotAssignments and upInside and wheelSlot and wheelSlot > 0 and (button == MOUSE_BUTTON_INDEX_RIGHT or
            (button == MOUSE_BUTTON_INDEX_LEFT and not IsSlotUsed(wheelSlot, QUICKSLOT_CATEGORY))) then
            CloseHoveredTooltip()
            hoveredSlot = nil
            hud.quickslotPicker:Open(wheelSlot, QUICKSLOT_BINDING_PREFIX .. wheelSlot)
        end
    end)
    return { control = control, slots = slots, active = active, height = activeSize, wheelWidth = quickWidth }
end

local function ReadQuickslotBinding(action)
    local text = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(action)
    return text ~= "" and text or nil
end

local function RefreshQuickslotBindings()
    local banditsBindings = {}
    if BUI and BUI.QuickSlots and type(BUI.QuickSlots.SelectQuickSlot) == "function" then
        for index = 1, 6 do
            banditsBindings[index] = ReadQuickslotBinding("BUI_QUICKSLOT_" .. index)
        end
    end
    local useBanditsOrder = next(banditsBindings) ~= nil
    playerLayout.trace.Sample("quickslot-bindings", "bandits-order", useBanditsOrder, "show-hotkeys", settings.showQuickslotHotkeys)
    for index, slot in ipairs(quickslots.slots) do
        local wheelSlot = useBanditsOrder and BANDITS_QUICKSLOT_ORDER[index] or index
        local binding, full = hud.quickslotPicker:GetTileBinding(QUICKSLOT_BINDING_PREFIX .. wheelSlot)
        if not binding and banditsBindings[index] then
            binding, full = hud.quickslotPicker:GetTileBinding("BUI_QUICKSLOT_" .. index)
        end
        slot.wheelSlot = wheelSlot
        slot.binding = full
        binding = binding or ""
        if slot.key:GetText() ~= binding then
            local fontSize = zo_clamp(math.floor(48 / math.max(1, #binding)), 6, 11)
            controlLayout[slot.key].fontSize = fontSize
            matrix.SetLabelSize(slot.key, fontSize)
            slot.key:SetText(binding)
        end
    end
    local activeKey = ReadQuickslotBinding("ACTION_BUTTON_9") or ""
    if quickslots.active.key:GetText() ~= activeKey then quickslots.active.key:SetText(activeKey) end
end

local function UpdateQuickslot(slot, index, selected, source)
    local used
    if source then
        used = source.quickslotIndex ~= nil
    else
        used = index and index > 0 and IsSlotUsed(index, QUICKSLOT_CATEGORY)
    end
    local showKey = settings.showQuickslotHotkeys and slot.key:GetText() ~= ""
    slot.key:SetHidden(not showKey)
    if slot.keyBackground then slot.keyBackground:SetHidden(not showKey) end
    slot.icon:SetHidden(not used)
    local highlighted = selected and (not slot.wheelSlot or settings.highlightSelectedQuickslot)
    local border = highlighted and COLORS.gold or COLORS.border
    themedBackdrops[slot.backdrop].edge = border
    slot.backdrop:SetEdgeColor(unpack(ThemeColor(border)))
    slot.bevel:SetAlpha(highlighted and 1 or 0.8)
    if not used then
        slot.quickslotIndex, slot.itemCount, slot.cooldownRemaining, slot.selected = nil, nil, nil, nil
        slot.frame.tooltip = settings.lockQuickslotAssignments and "Empty quickslot. Assignments locked."
            or "Empty quickslot. Click to assign."
        slot.text:SetText(not settings.lockQuickslotAssignments and settings.showEmptyQuickslotHint and "+" or "")
        if themedControls[slot.text] ~= COLORS.text then SetThemedColor(slot.text, COLORS.text) end
        return
    end

    slot.quickslotIndex, slot.selected = index, selected
    if source then
        slot.slotTexture = source.slotTexture
        slot.itemCount, slot.cooldownRemaining = source.itemCount, source.cooldownRemaining
        slot.frame.tooltip = source.frame.tooltip
    else
        slot.slotTexture = GetSlotTexture(index, QUICKSLOT_CATEGORY)
        slot.itemCount = GetSlotItemCount(index, QUICKSLOT_CATEGORY)
        slot.cooldownRemaining = ReadSlotCooldown(index, QUICKSLOT_CATEGORY)
        slot.frame.tooltip = GetSlotName(index, QUICKSLOT_CATEGORY)
    end
    SetIconTexture(slot, slot.slotTexture)
    local showCount = settings.showQuickslotCount and slot.itemCount and slot.itemCount > 0
    local showCooldown = settings.showQuickslotCooldowns and slot.cooldownRemaining > 0
    local status, color = "", COLORS.text
    if showCount and (not showCooldown or settings.quickslotCounterPriority == "count") then
        status = NumberText(slot.itemCount)
        if slot.itemCount <= settings.quickslotLowCountWarning then color = COLORS.cooldownText end
    elseif showCooldown then
        status = math.ceil(slot.cooldownRemaining / 1000) .. "s"
    end
    slot.text:SetText(status)
    if themedControls[slot.text] ~= color then SetThemedColor(slot.text, color) end
end

local function UpdateQuickslots(refreshBindings)
    if refreshBindings then RefreshQuickslotBindings() end
    local wheel, active = settings.showQuickslotWheel, playerLayout:ShowActiveQuickslot()
    if quickslots.wheelVisible ~= wheel or quickslots.activeVisible ~= active then
        quickslots.wheelVisible, quickslots.activeVisible = wheel, active
        local activeX = wheel and quickslots.wheelWidth + QUICK_GAP or 0
        local width = active and activeX + quickslots.height or quickslots.wheelWidth
        SetLayoutWidth(quickslots.control, width)
        AnchorControl(quickslots.active.cell, TOPLEFT, quickslots.control, activeX, 0)
        quickslots.active.cell:SetHidden(not active)
        for _, slot in ipairs(quickslots.slots) do slot.cell:SetHidden(not wheel) end
    end
    local current = GetCurrentQuickslot()
    local selectedSlot
    if wheel then
        for _, slot in ipairs(quickslots.slots) do
            local selected = slot.wheelSlot == current
            UpdateQuickslot(slot, slot.wheelSlot, selected)
            if selected then selectedSlot = slot end
        end
    end
    if active then UpdateQuickslot(quickslots.active, current, true, selectedSlot) end
end

local function ReadPower(unit, power)
    local current, maximum, effective = GetUnitPower(unit, power)
    return current or 0, effective and effective > 0 and effective or (maximum or 0)
end

function playerLayout.ReadShieldValues(unit)
    local amount, maximum = GetUnitAttributeVisualizerEffectInfo(unit, ATTRIBUTE_VISUAL_POWER_SHIELDING,
        STAT_MITIGATION, ATTRIBUTE_HEALTH, POWER_HEALTH)
    return amount or 0, maximum or 0
end

local function ReadShield(unit)
    return (playerLayout.ReadShieldValues(unit))
end

local function SetShield(display, amount, maximum)
    display.value:SetText(amount ~= nil and NumberText(amount) or "–")
    SetMeter(display.meter, Ratio(amount, maximum), unpack(COLORS.shield))
end

local function UnitName(unit)
    local name = GetUnitName(unit)
    if name == "" then name = GetUnitDisplayName(unit) end
    return zo_strformat(SI_UNIT_NAME, name or "")
end

local function Experience(level)
    if IsUnitChampion(PLAYER) then
        local points = GetPlayerChampionPointsEarned()
        return GetPlayerChampionXP(), GetNumChampionXPInChampionPoint(points), string.format("CP %d XP", points)
    end
    return GetUnitXP(PLAYER), GetNumExperiencePointsInLevel(level), string.format("Lv. %d XP", level)
end

function playerLayout.AttributeTooltip()
    local lines = {"Attributes", "Current / Maximum"}
    local function AddReadout(name, current, maximum)
        lines[#lines + 1] = name .. "  " .. NumberText(current) .. " / " .. NumberText(maximum)
    end
    AddReadout("Health", ReadPower(PLAYER, POWER_HEALTH))
    AddReadout("Magicka", ReadPower(PLAYER, POWER_MAGICKA))
    AddReadout("Stamina", ReadPower(PLAYER, POWER_STAMINA))
    AddReadout("Shield", playerLayout.ReadShieldValues(PLAYER))
    AddReadout("XP", Experience(GetUnitLevel(PLAYER)))
    if IsMounted() then AddReadout("Mount Stamina", ReadPower(PLAYER, POWER_MOUNT)) end
    return table.concat(lines, "\n")
end

function alertResize.DrawResource(resource, ratio)
    if resource.color then
        SetMeter(resource.meter, ratio, unpack(ThemeColor(resource.color)))
    else
        SetMeter(resource.meter, ratio, HealthColor(ratio))
    end
end

function alertResize.DrawDamageFlash(health, now)
    local flash = health.damageFlash
    local progress = (now - health.damageFlashStarted) / alertResize.damageFlashDuration
    if progress >= 1 then
        health.damageFlashStarted = nil
        flash.control:SetHidden(true)
        return
    end
    SetCapsuleWidth(flash, health.meter.track.control:GetWidth())
    flash.control:SetAlpha(0.85 * (1 - progress))
    flash.control:SetHidden(false)
end

function alertResize.SetResourceTarget(resource, current, maximum, ratio, now)
    local previousMaximum = resource.lastMaximum
    if not previousMaximum or previousMaximum <= 0 or maximum <= 0 then
        resource.displayRatio = ratio
        resource.tweenStarted = nil
    elseif ratio ~= resource.targetRatio then
        resource.tweenFrom = resource.displayRatio
        resource.tweenStarted = resource.displayRatio ~= ratio and now or nil
    end
    local tookDamage = resource.damageFlash and maximum > 0 and maximum == previousMaximum
        and current < resource.lastAmount
    resource.lastAmount, resource.lastMaximum, resource.targetRatio = current, maximum, ratio
    alertResize.DrawResource(resource, resource.displayRatio)
    if tookDamage then
        resource.damageFlashStarted = now
        alertResize.DrawDamageFlash(resource, now)
    end
end

function alertResize.ResetResources()
    local health = resources.primary[2]
    if not health.lastMaximum then return end
    for _, resource in ipairs(resources.primary) do
        resource.lastMaximum, resource.tweenStarted = nil, nil
    end
    health.damageFlashStarted = nil
    health.damageFlash.control:SetHidden(true)
end

function alertResize.AdvanceResources(now)
    for _, resource in ipairs(resources.primary) do
        if resource.tweenStarted then
            local progress = Clamp((now - resource.tweenStarted) / alertResize.resourceDuration, 0, 1)
            local from, target = resource.tweenFrom, resource.targetRatio
            resource.displayRatio = from + (target - from) * alertResize.Ease(progress)
            if progress >= 1 then resource.tweenStarted = nil end
            alertResize.DrawResource(resource, resource.displayRatio)
        end
        if resource.damageFlashStarted then alertResize.DrawDamageFlash(resource, now) end
    end
end

local function UpdateAttributes(view, level, now, previewHealth)
    local preview = previewHealth ~= nil
    local mode = not preview and playerLayout:IsMode()
    local mounted = mode and playerLayout.mode.target == 0 and IsMounted()
    local showShield = mode or settings.showPlayerShield
    local showXP = mode or settings.showXP
    local showMount = not mode and settings.showMountStamina
    if not mode then
        view.shield.control:SetHidden(not showShield)
        view.primary[1].control:SetHidden(false)
        view.primary[2].control:SetHidden(false)
        if view == resources then
            view.shield.control:SetAlpha(1)
            view.primary[1].control:SetAlpha(1)
            view.primary[2].control:SetAlpha(1)
        end
    end
    view.xp.control:SetHidden(not showXP)
    view.mount.control:SetHidden(not showMount)
    if mounted ~= view.showingMount then
        local caption = mounted and "Mount Stamina" or "Stamina"
        local title = view.primary[3].title
        matrix.Caption(title, caption)
        local width = controlLayout[view.primary[3].control].width
        SetLayoutWidth(title, math.max(1, width - (mounted and 32 or 44)))
        view.showingMount = mounted
    end
    local healthRatio, magickaRatio, staminaRatio
    for _, resource in ipairs(view.primary) do
        local current, maximum
        if preview then
            maximum = 20000
            current = maximum * (resource.power == POWER_HEALTH and previewHealth or 0.8)
        else
            local power = mounted and resource.power == POWER_STAMINA and POWER_MOUNT or resource.power
            current, maximum = ReadPower(PLAYER, power)
        end
        local ratio = Ratio(current, maximum)
        local isStamina = resource.power == POWER_STAMINA
        resource.value:SetText(isStamina and (maximum > 0 and PercentText(ratio) or "–") or NumberText(current))
        local detail = ""
        if settings.attributeMax then detail = "Max " .. NumberText(maximum) end
        if settings.attributePercent and not isStamina then
            detail = detail == "" and PercentText(ratio) or detail .. "  ·  " .. PercentText(ratio)
        end
        resource.detail:SetText(detail)
        if preview then
            alertResize.DrawResource(resource, ratio)
        else
            alertResize.SetResourceTarget(resource, current, maximum, ratio, now)
        end
        if resource.power == POWER_HEALTH then
            healthRatio = maximum > 0 and ratio or nil
            if showShield then SetShield(view.shield, preview and 3000 or ReadShield(PLAYER), maximum) end
        else
            if maximum > 0 then
                if resource.power == POWER_MAGICKA then magickaRatio = ratio end
                if resource.power == POWER_STAMINA then staminaRatio = ratio end
            end
        end
    end

    if showXP then
        local experience, maximum, title
        if preview then
            experience, maximum, title = 12000, 20000, "Lv. 50 XP"
        else
            experience, maximum, title = Experience(level)
        end
        local xpRatio = Ratio(experience, maximum)
        local hasGoal = maximum and maximum > 0
        view.xp.title:SetText(activePalette == THEMES.matrix and title:upper() or title)
        view.xp.value:SetText(hasGoal and PercentText(xpRatio) or "–")
        SetMeter(view.xp.meter, xpRatio, unpack(ThemeColor(COLORS.xp)))
    end

    if showMount then
        local mountStamina, mountMaximum = 0, 0
        if preview then
            mountStamina, mountMaximum = 75, 100
        elseif IsMounted() then
            mountStamina, mountMaximum = ReadPower(PLAYER, POWER_MOUNT)
        end
        local mountRatio = Ratio(mountStamina, mountMaximum)
        view.mount.value:SetText(mountMaximum > 0 and PercentText(mountRatio) or "–")
        SetMeter(view.mount.meter, mountRatio, unpack(ThemeColor(COLORS.mount)))
    end
    local height = 42
    if showXP then
        height = RESOURCE_PANEL_HEIGHT + (activePalette == THEMES.matrix and 5 or 0)
    elseif showShield or showXP or showMount then
        height = activePalette == THEMES.matrix and 71 or 68
    end
    return height * playerLayout.attributeHeightScale, healthRatio, magickaRatio, staminaRatio
end

function groupActions.RemovalMode()
    if not settings.showGroupManagement or not IsUnitGroupLeader(PLAYER) or not IsGroupModificationAvailable() then return end
    return DoesGroupModificationRequireVote() and "Vote Kick" or "Kick"
end

function groupActions.Matches(tag, target)
    return (GetRawUnitName(tag) or "") == target.character and (GetUnitDisplayName(tag) or "") == target.account
end

function groupActions.RegisterDialog()
    ZO_Dialogs_RegisterCustomDialog(groupActions.dialog, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = function(dialog) return dialog.data.mode end },
        mainText = { text = function(dialog) return dialog.data.prompt end },
        buttons = {
            {
                text = SI_DIALOG_ACCEPT,
                callback = function(dialog)
                    local target = dialog.data
                    if target.mode ~= groupActions.RemovalMode() then return end
                    local ownTag = GetLocalPlayerGroupUnitTag()
                    if not ownTag then return end
                    for index = 1, GetGroupSize() do
                        local tag = GetGroupUnitTagByIndex(index)
                        if tag and tag ~= ownTag and groupActions.Matches(tag, target) then
                            if target.mode == "Vote Kick" then
                                BeginGroupElection(GROUP_ELECTION_TYPE_KICK_MEMBER, ZO_GROUP_ELECTION_DESCRIPTORS.NONE, tag)
                            else
                                GroupKick(tag)
                            end
                            return
                        end
                    end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

function groupActions.Activate(action)
    if not settings.showGroupManagement or playerLayout:IsMode() and playerLayout.mode.target == 1 then return end
    if not action.mode then return end
    playerLayout.trace.Event("group-action", action.mode)
    if action.mode == "Leave Group" then
        if GetGroupSize() > 0 then ZO_Dialogs_ShowPlatformDialog("GROUP_LEAVE_DIALOG") end
        return
    end
    local ownTag = GetLocalPlayerGroupUnitTag()
    if not ownTag or action.mode ~= groupActions.RemovalMode() or action.tag == ownTag
        or not groupActions.Matches(action.tag, action) then return end
    local name = UnitName(action.tag)
    if action.account ~= "" and action.account ~= name then name = name .. " (" .. action.account .. ")" end
    local prompt = action.mode == "Vote Kick" and "Start a vote to kick " or "Kick "
    ZO_Dialogs_ShowPlatformDialog(groupActions.dialog, {
        mode = action.mode, character = action.character, account = action.account, prompt = prompt .. name .. " from the group?",
    })
end

function groupActions.TravelTarget(tag, ownTag, account)
    if not settings.showGroupTravel or not tag or tag == "" or not ownTag or ownTag == "" or tag == ownTag
        or not IsUnitOnline(tag) or not CanJumpToGroupMember(tag) then return end
    account = account or GetUnitDisplayName(tag)
    if account and account ~= "" then return account end
    local name = GetUnitName(tag)
    if name and name ~= "" then return name end
end

function groupActions.Create(details)
    local action = {}
    action.button, action.label = CreateHudButton(details, 90, 24, 110, 14, function()
        groupActions.Activate(action)
    end)
    action.button:SetHidden(true)

    local travelLabel
    action.travelButton, travelLabel = CreateHudButton(details, 64, 24, 136, 14, function()
        if playerLayout:IsMode() and playerLayout.mode.target == 1 then return end
        local target = groupActions.TravelTarget(action.tag, GetLocalPlayerGroupUnitTag())
        if target and target == action.travelTarget then
            playerLayout.trace.Event("travel-to-group-member")
            JumpToGroupMember(target)
        end
    end)
    travelLabel:SetText("Travel")
    action.travelButton.tooltip = "Travel to Player"
    AttachHudTooltip({ frame = action.travelButton, tooltipSetting = "showGroup" })
    action.travelButton:SetHidden(true)
    return action
end

function groupActions.Update(row, tag, mode, ownTag, character, account)
    local action = row.action
    if mode and mode ~= "Leave Group" then
        action.character, action.account = character, account
        if action.character == "" and action.account == "" then mode = nil end
    end
    local travelTarget = groupActions.TravelTarget(tag, ownTag, account)
    action.tag = tag
    if action.mode == mode and action.travelTarget == travelTarget then return end
    action.mode = mode
    action.travelTarget = travelTarget
    action.button:SetHidden(not mode)
    action.label:SetText(mode or "")
    action.travelButton:SetHidden(not travelTarget)

    local roleWidth = mode and 106 or 200
    if travelTarget then
        local travelX = mode and 42 or 136
        AnchorControl(action.travelButton, TOPLEFT, row.details, travelX, 14)
        roleWidth = travelX - 4
    end
    SetLayoutWidth(row.roleName, roleWidth)
end

function groupLayout.ShieldSpace()
    return settings.showGroupShield and 22 or 0
end

function groupLayout.CardHeight(mode)
    if mode then
        return playerLayout.mode.Mix(groupLayout.explorationHeight, groupLayout.combatHeight, playerLayout.mode.progress)
    end
    local showActions = settings.showGroupTravel or settings.showGroupManagement
    local detailSpace = showActions and 24 or (settings.showGroupRoles and 16 or 0)
    local partyHeight = GROUP_CARD_HEIGHT + groupLayout.ShieldSpace() + detailSpace
    return math.max(partyHeight, settings.showCompanion and settings.showCompanionShield and 74 or 52)
end

function groupLayout.PositionBuffStrip(strip, card, top, showBuffs)
    if controlLayout[strip.control].y ~= top then
        AnchorControl(strip.control, TOPLEFT, card, 8, top)
    end
    return showBuffs and groupLayout.buffSize + 6 or 0
end

function groupLayout.ShowPartyBuffRow()
    return settings.showGroupBuffs or settings.showCompanion and settings.showCompanionBuffs
end

function groupLayout.FramePadding()
    if activePalette == THEMES.matrix then return 7, 5 end
    return 0, 0
end

function groupLayout.PadFrame(background, card)
    local x, y = groupLayout.FramePadding()
    local width = GROUP_CARD_WIDTH + 2 * x
    local bounds = controlLayout[background]
    if bounds.width ~= width then SetLayoutWidth(background, width) end
    if bounds.x ~= -x or bounds.y ~= -y then AnchorControl(background, TOPLEFT, card, -x, -y) end
end

function groupLayout.CreateMeter(parent, height, x, y, isShield, width)
    local meter = CreateMeter(parent, width or 200, height, x, y, nil, nil, true)
    if isShield then meter.flat.track:SetCenterColor(0.14, 0.22, 0.32, 1) end
    return meter
end

function groupLayout.SetHealth(meter, ratio)
    SetMeter(meter, ratio, unpack(ThemeColor(COLORS.green)))
end

function groupLayout.CreateCombatMeters(card)
    local width, readoutWidth, gap = 200, 56, 5
    local healthHeight, shieldHeight, shieldY = 14, 12, 20
    local meterWidth = width - readoutWidth - gap
    local readoutX = width - readoutWidth
    local control = Control(card, CT_CONTROL, width, groupLayout.combatMetersHeight, 8, groupLayout.combatMetersTop)
    control:SetHidden(true)
    return {
        control = control,
        health = groupLayout.CreateMeter(control, healthHeight, 0, 0, false, meterWidth),
        shield = groupLayout.CreateMeter(control, shieldHeight, 0, shieldY, true, meterWidth),
        healthValue = Label(control, readoutWidth, healthHeight, readoutX, 0, 12, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
        shieldValue = Label(control, readoutWidth, shieldHeight, readoutX, shieldY, 12, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
    }
end

function groupLayout.CreatePlayerDetails(card)
    local control = Control(card, CT_CONTROL, 200, 111, 8, 24)
    local function Field(width, x, y, color, alignment)
        return Label(control, width, 15, x, y, 12, color, alignment, false, true)
    end
    control:SetHidden(true)
    return {
        control = control,
        secondaryName = Field(122, 0, 0, COLORS.text),
        membership = Field(76, 124, 0, COLORS.gold, TEXT_ALIGN_RIGHT),
        className = Field(94, 0, 16, COLORS.gold),
        role = Field(103, 97, 16, COLORS.text, TEXT_ALIGN_RIGHT),
        race = Field(83, 0, 32, COLORS.text),
        alliance = Field(114, 86, 32, COLORS.text, TEXT_ALIGN_RIGHT),
        level = Field(75, 0, 48, COLORS.text),
        champion = Field(122, 78, 48, COLORS.text, TEXT_ALIGN_RIGHT),
        zone = Field(200, 0, 64, COLORS.magicka),
        title = Field(200, 0, 80, COLORS.muted),
        status = Field(88, 0, 96, COLORS.text),
        condition = Field(109, 91, 96, COLORS.text, TEXT_ALIGN_RIGHT),
    }
end

function groupLayout.FadeModeContent(row)
    if not row or not row.combatMeters then return end
    local progress = playerLayout.mode.progress
    local detailAlpha = 1 - alertResize.Ease(Clamp(progress / 0.45, 0, 1))
    local combatStart = row.playerDetails and 0.45 or groupLayout.companionMeterFadeStart
    local combatAlpha = alertResize.Ease(Clamp((progress - combatStart) / (1 - combatStart), 0, 1))
    local meters = row.combatMeters.control
    meters:SetHidden(combatAlpha == 0)
    meters:SetAlpha(combatAlpha)
    if row.label then
        row.label:SetHidden(detailAlpha == 0)
        row.label:SetAlpha(detailAlpha)
        local nameTop = playerLayout.mode.Mix(activePalette == THEMES.matrix and 17 or 4, 6, progress)
        if controlLayout[row.name].y ~= nameTop then AnchorControl(row.name, TOPLEFT, row.control, 8, nameTop) end
    end
    if row.playerDetails then
        local details = row.playerDetails.control
        details:SetHidden(detailAlpha == 0)
        details:SetAlpha(detailAlpha)

        local action = row.action
        local actionY = row.contentHeight - (row.detailsAt or 25) - 24
        local travelX = action.mode and 42 or 136
        local travelBounds, buttonBounds = controlLayout[action.travelButton], controlLayout[action.button]
        if travelBounds.x ~= travelX or travelBounds.y ~= actionY then
            AnchorControl(action.travelButton, TOPLEFT, row.details, travelX, actionY)
        end
        if buttonBounds.y ~= actionY then AnchorControl(action.button, TOPLEFT, row.details, 110, actionY) end
        action.button:SetAlpha(detailAlpha)
        action.travelButton:SetAlpha(detailAlpha)
        action.button:SetHidden(detailAlpha == 0 or not action.mode)
        action.travelButton:SetHidden(detailAlpha == 0 or not action.travelTarget)
    end
end

function groupLayout.UpdateCombatMeters(row, unit, current, maximum)
    local meters = row.combatMeters
    local available = unit and maximum and maximum > 0
    local healthRatio = Ratio(current, maximum)
    local shieldAmount = available and ReadShield(unit)
    groupLayout.SetHealth(meters.health, healthRatio)
    SetMeter(meters.shield, Ratio(shieldAmount, maximum), unpack(COLORS.shield))
    meters.healthValue:SetText(available and PercentText(healthRatio) or "–")
    meters.shieldValue:SetText(available and NumberText(shieldAmount) or "–")
    groupLayout.FadeModeContent(row)
end

function groupLayout.SetRowMode(row, mode)
    if row.modeLayout == mode then return end
    row.modeLayout = mode
    local action = row.action
    row.health.track.control:SetHidden(mode)
    row.shield.control:SetHidden(mode or not settings.showGroupShield)
    row.maximum:SetHidden(mode)
    row.className:SetHidden(mode)
    SetLayoutWidth(row.name, mode and 200 or 147)
    SetLayoutWidth(row.className, mode and 200 or 114)
    AnchorControl(row.name, TOPLEFT, row.card, 8, mode and 6 or 4)
    for _, layout in ipairs({{row.name, mode and 15 or 13}, {row.className, mode and 13 or 11},
            {row.roleName, mode and 13 or 12}}) do
        local label, size = unpack(layout)
        local bounds = controlLayout[label]
        bounds.fontSize = size
        SetFontForWidth(label, bounds.font, size, bounds.layout.widthRatio)
    end
    row.detailsAt = nil
    if mode and not row.combatMeters then
        row.combatMeters = groupLayout.CreateCombatMeters(row.card)
        row.playerDetails = groupLayout.CreatePlayerDetails(row.card)
    elseif not mode and row.combatMeters then
        row.combatMeters.control:SetHidden(true)
        row.playerDetails.control:SetHidden(true)
    end
    if not mode and action then
        action.button:SetAlpha(1)
        action.travelButton:SetAlpha(1)
        action.button:SetHidden(not action.mode)
        action.travelButton:SetHidden(not action.travelTarget)
        local travelX = action.mode and 42 or 136
        AnchorControl(action.button, TOPLEFT, row.details, 110, 14)
        AnchorControl(action.travelButton, TOPLEFT, row.details, travelX, 14)
        SetLayoutWidth(row.roleName, action.travelTarget and travelX - 4 or (action.mode and 112 or 200))
    end
end

local function CreateGroupRow(parent)
    local height = groupLayout.CardHeight()
    local control = Control(parent, CT_CONTROL, GROUP_CARD_WIDTH, height, 0, 0)
    local card = Control(control, CT_CONTROL, GROUP_CARD_WIDTH, height, 0, 0)
    local background = Backdrop(card, GROUP_CARD_WIDTH, height, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(background)
    local name = Label(card, 147, 17, 8, 4, 13, COLORS.text, nil, true)
    AttachHudTooltip({ frame = name, tooltipSetting = "showGroupRoles", showInGeurtsyMode = true })
    local percent = Label(card, 54, 17, 154, 4, 11, COLORS.text, TEXT_ALIGN_RIGHT)
    local buffs = CreateBuffs(card, 7, groupLayout.buffSize, 200, 8, height)
    local health = groupLayout.CreateMeter(card, 7, 8, 22)
    local shieldControl = Control(card, CT_CONTROL, 200, 21, 8, 31)
    local shieldTitle = Label(shieldControl, 38, 14, 0, 6, 10, COLORS.muted)
    shieldTitle:SetText("Shield")
    local shield = {
        control = shieldControl,
        value = Label(shieldControl, 54, 14, 146, 6, 11, COLORS.text, TEXT_ALIGN_RIGHT),
        meter = groupLayout.CreateMeter(shieldControl, 5, 0, 0, true),
    }
    local detailsY = 30 + groupLayout.ShieldSpace()
    local details = Control(card, CT_CONTROL, 200, height - detailsY, 8, detailsY)
    local className = Label(details, 114, 14, 0, 0, 11, COLORS.gold, TEXT_ALIGN_LEFT, true)
    local maximum = Label(details, 82, 14, 118, 0, 11, COLORS.muted, TEXT_ALIGN_RIGHT)
    local roleName = Label(details, 200, 14, 0, 16, 12, COLORS.text, TEXT_ALIGN_LEFT, true)
    local action = parent == groupWindow and groupActions.Create(details) or nil
    return { control = control, card = card, background = background, name = name, percent = percent, buffs = buffs, health = health,
        className = className, maximum = maximum, roleName = roleName, shield = shield, details = details, action = action,
        cardHeight = height, alertScale = 1 }
end

local function UnitLevelText(unit)
    if IsUnitChampion(unit) then
        local points = GetUnitChampionPoints(unit)
        if points and points > 0 then return "CP " .. NumberText(points) end
    end
    local level = GetUnitLevel(unit)
    if level and level > 0 then return "Lv " .. level end
end

function indicatorLayout.target:Create()
    local width, height = indicators.width, self.baseHeight
    local padding, healthWidth = self.padding, self.healthWidth
    local contentWidth = width - 2 * padding
    local panel = Control(root, CT_CONTROL, width, height, 0, 0)
    panel:ClearAnchors()
    panel:SetAnchor(TOP, indicators.control, BOTTOM, 0, self.upkeepGap)
    panel:SetClampedToScreen(true)
    panel:SetHidden(true)
    local background = Backdrop(panel, width, height, 0, 0, COLORS.panel, COLORS.border)
    background:ClearAnchors()
    background:SetAnchorFill(panel)
    matrix.RoundPanel(background, nil, nil, 0.20)

    self.control, self.width = panel, width
    self.name = Label(panel, contentWidth - healthWidth - 12, 20, padding, 8, 14, COLORS.text, nil, true, true)
    self.health = Label(panel, healthWidth, 20, 0, 0, 11, COLORS.text, TEXT_ALIGN_RIGHT, true, true)
    AnchorControl(self.health, TOPRIGHT, panel, -padding, 8)
    self.percent = Label(panel, self.percentWidth, 16, 0, 0, 12, COLORS.text, TEXT_ALIGN_RIGHT, true, true)
    AnchorControl(self.percent, TOPRIGHT, panel, -padding, 28)
    self.meter = CreateMeter(panel, contentWidth - self.percentWidth - 6, 8, padding, 32, nil, nil, true)
    local track = self.meter.track.control
    self.shield = matrix.Solid(track, DL_OVERLAY, unpack(COLORS.shield))
    self.shield:SetAnchor(TOPLEFT, track, TOPLEFT, 1, 1)
    self.shield:SetHeight(3)
    self.shield:SetHidden(true)
    self.reaction = Label(panel, contentWidth, self.detailHeight, padding, height - 4, 12, COLORS.muted, nil, true, true)
    self.shieldValue = Label(panel, healthWidth, self.detailHeight, 0, 0, 11, COLORS.shield, TEXT_ALIGN_RIGHT, true, true)
    AnchorControl(self.shieldValue, TOPRIGHT, panel, -padding, height - 4)
    self.lastTargetLabel = Label(panel, contentWidth, self.detailHeight, padding, 0, 11, COLORS.muted, nil, true, true)
    matrix.Caption(self.lastTargetLabel, "Last target")
    self.lastTargetLabel:SetHidden(true)
    self.detailLines = {}
    for index = 1, 3 do
        self.detailLines[index] = Label(panel, contentWidth, self.detailHeight, padding, 0, 12, COLORS.text, nil, false, true)
    end
    self.debuffs = CreateBuffs(panel, 9, 28, contentWidth, padding, 0, false, 1, true)
end

function indicatorLayout.target:ApplyLayout()
    local panel, upkeep = self.control, indicators.control
    local mode = playerLayout:IsMode()
    local combatProgress = mode and playerLayout.mode.progress or (playerLayout.inCombat and 1 or 0)
    local _, insetY = playerLayout.HudEdgeInset()
    local combatTop = mode and insetY or self.combatTop
    local upkeepGap = mode and insetY or self.upkeepGap
    local growth = 1 + settings.targetCombatGrowth / 100 * combatProgress
    local scale = (mode and indicators.preferredScale or upkeep:GetScale()) * growth
    local width = math.max(190, math.floor(indicators.width * settings.targetWidthPercent / 100 + 0.5))
    if mode then
        local editor = playerLayout.editor
        local baseHeight = self.naturalHeight or self.baseHeight * indicatorLayout.HeightScale()
        local defaultWidth = indicators.naturalWidth * settings.targetWidthPercent / 100 * growth
        local desiredWidth = Clamp(editor:Get("targetWidth", true, defaultWidth),
            math.min(200, root:GetWidth() * 0.2), root:GetWidth() * 0.8)
        local desiredHeight = Clamp(editor:Get("targetHeight", false, baseHeight * scale), 28,
            math.max(28, root:GetHeight() * 0.25))
        scale = math.min(scale, desiredHeight / baseHeight, desiredWidth / 190)
        width = desiredWidth / scale
        self.dockedHeight = desiredHeight / scale
        panel:SetHeight(self.dockedHeight)
    else
        self.dockedHeight = nil
    end
    if panel:GetScale() ~= scale then panel:SetScale(scale) end
    local showNumbers = settings.targetHealthReadout == "numbers" or settings.targetHealthReadout == "both"
    local showPercent = settings.targetHealthReadout == "percent" or settings.targetHealthReadout == "both"
    local layoutChanged = not self.displayHealthWidth or self.width ~= width or self.showNumbers ~= showNumbers
        or self.showPercent ~= showPercent or self.showMeter ~= settings.targetShowHealthBar
    if layoutChanged then
        self.width, self.showNumbers, self.showPercent, self.showMeter = width, showNumbers, showPercent, settings.targetShowHealthBar
        local contentWidth = width - 2 * self.padding
        self.displayHealthWidth = math.min(self.healthWidth, math.floor(contentWidth * 0.48))
        local meterWidth = contentWidth - (showPercent and self.percentWidth + 6 or 0)
        panel:SetWidth(width)
        self.name:SetWidth(contentWidth - (showNumbers and self.displayHealthWidth + 12 or 0))
        self.health:SetWidth(self.displayHealthWidth)
        self.shieldValue:SetWidth(self.displayHealthWidth)
        self.health:SetHidden(not showNumbers)
        self.percent:SetHidden(not showPercent)
        self.meter.track.control:SetHidden(not self.showMeter)
        playerLayout.ResizeMeter(self.meter, meterWidth)
        self.headerHeight = (self.showMeter or showPercent) and self.baseHeight or self.baseHeight - 17
        self.heightScale = nil
        self.debuffs.width = contentWidth
        self.debuffs.control:SetWidth(contentWidth)
        self.lastTargetLabel:SetWidth(contentWidth)
        for _, label in ipairs(self.detailLines) do label:SetWidth(contentWidth) end
    end

    local parent, relativePoint, x, y = root, TOP, 0, combatTop
    if combatProgress == 0 or playerLayout.editor.active then
        parent, relativePoint, y = upkeep, BOTTOM, upkeepGap
    elseif combatProgress < 1 then
        local top = upkeep:GetBottom() - root:GetTop() + upkeepGap
        y = playerLayout.mode.Mix(top, combatTop, combatProgress)
    end
    local anchored, _, previousParent, previousPoint, previousX, previousY = panel:GetAnchor(0)
    if not anchored or previousParent ~= parent or previousPoint ~= relativePoint or previousX ~= x or previousY ~= y then
        panel:ClearAnchors()
        panel:SetAnchor(TOP, parent, relativePoint, x, y)
    end
end

function indicatorLayout.target:Accepts(reaction, isPlayer)
    local filter = settings.targetInfoFilter
    return filter == "all"
        or filter == "hostile" and reaction == UNIT_REACTION_HOSTILE
        or filter == "threats" and (reaction == UNIT_REACTION_HOSTILE or reaction == UNIT_REACTION_NEUTRAL)
        or filter == "players" and isPlayer
        or filter == "npcs" and not isPlayer
end

function indicatorLayout.target:Forget()
    self.hasLiveTarget = false
    if not self.lastTarget then return end
    self.lastTarget, self.detailsWidth = nil, nil
    if self.debuffs then self.debuffs.effects, self.debuffs.personalEffects = {}, nil end
end

function indicatorLayout.target:ReadDetails(target)
    local unit = self.unitTag
    local reaction = GetUnitReaction(unit)
    local enemy = reaction == UNIT_REACTION_HOSTILE or reaction == UNIT_REACTION_NEUTRAL
    local isPlayer = IsUnitPlayer(unit)
    target.reaction, target.isPlayer = reaction, isPlayer
    target.difficulty = enemy and not isPlayer and self.difficulties[GetUnitDifficulty(unit)] or nil
    target.identity, target.title, target.targetName = "", "", ""
    if isPlayer then
        local account = GetUnitDisplayName(unit) or ""
        local alliance = GetUnitAlliance(unit)
        local allianceName = alliance and alliance > 0 and GetAllianceName(alliance) or ""
        local separator = account ~= "" and allianceName ~= "" and "  ·  " or ""
        target.identity = account .. separator .. allianceName
        target.title = GetUnitTitle(unit) or ""
    else
        local caption = GetUnitCaption(unit)
        if caption and caption ~= "" then target.identity = zo_strformat(SI_TOOLTIP_UNIT_CAPTION, caption) end
    end
    if enemy and DoesUnitExist("reticleovertarget") then
        local name = AreUnitsEqual("reticleovertarget", PLAYER) and "You" or UnitName("reticleovertarget")
        if name ~= "" then target.targetName = "Targeting " .. name end
    end
end

function indicatorLayout.target:UpdateDetails(hasTarget, now, refreshDebuffs)
    local target = self.lastTarget
    local shield = settings.targetShowShield and target and target.shield or 0
    local heightScale = indicatorLayout.HeightScale()
    local heightChanged = self.heightScale ~= heightScale
    if not refreshDebuffs and not heightChanged and self.hasTarget == hasTarget and self.shieldAmount == shield
        and self.detailsWidth == self.width then return end
    self.hasTarget, self.shieldAmount, self.detailsWidth = hasTarget, shield, self.width
    local panel = self.control
    if heightChanged then
        self.heightScale = heightScale
        self.name:SetHeight(20 * heightScale)
        self.health:SetHeight(20 * heightScale)
        self.percent:SetHeight(16 * heightScale)
        self.reaction:SetHeight(self.detailHeight * heightScale)
        self.shieldValue:SetHeight(self.detailHeight * heightScale)
        self.lastTargetLabel:SetHeight(self.detailHeight * heightScale)
        for _, label in ipairs(self.detailLines) do label:SetHeight(self.detailHeight * heightScale) end
        AnchorControl(self.name, TOPLEFT, panel, self.padding, 8 * heightScale)
        AnchorControl(self.health, TOPRIGHT, panel, -self.padding, 8 * heightScale)
        AnchorControl(self.percent, TOPRIGHT, panel, -self.padding, 28 * heightScale)
        AnchorControl(self.meter.track.control, TOPLEFT, panel, self.padding, 32 * heightScale)
        AnchorControl(self.reaction, TOPLEFT, panel, self.padding, (self.headerHeight - 4) * heightScale)
        AnchorControl(self.shieldValue, TOPRIGHT, panel, -self.padding, (self.headerHeight - 4) * heightScale)
        self.debuffs.control:SetScale(heightScale)
    end
    local disposition = target and self.reactions[target.reaction]
    local reactionText = settings.targetShowReaction and disposition and disposition[1] or ""
    if settings.targetShowDifficulty and target and target.difficulty then
        reactionText = reactionText ~= "" and (reactionText .. "  ·  " .. target.difficulty) or target.difficulty
    end
    local shieldText = shield > 0 and ("Shield " .. NumberText(shield)) or ""
    local width = self.width - 2 * self.padding
    self.reaction:SetWidth(shield > 0 and width - self.displayHealthWidth - 8 or width)
    SetThemedColor(self.reaction, disposition and COLORS[disposition[2]] or COLORS.muted)
    self.reaction:SetText(reactionText)
    self.shieldValue:SetText(shieldText)

    local y = self.headerHeight - 4
    if reactionText ~= "" or shieldText ~= "" then y = y + self.detailHeight end
    local showLastTarget = target ~= nil and not hasTarget
    self.lastTargetLabel:SetHidden(not showLastTarget)
    if showLastTarget then
        AnchorControl(self.lastTargetLabel, TOPLEFT, panel, self.padding, y * heightScale)
        y = y + self.detailHeight
    end
    local details = {
        settings.targetShowIdentity and target and target.identity or "",
        settings.targetShowTitle and target and target.title or "",
        settings.targetShowTargetsTarget and target and target.targetName or "",
    }
    for index, label in ipairs(self.detailLines) do
        local value = details[index]
        label:SetText(value)
        label:SetHidden(value == "")
        if value ~= "" then
            AnchorControl(label, TOPLEFT, panel, self.padding, y * heightScale)
            y = y + self.detailHeight
        end
    end

    if refreshDebuffs then
        UpdateBuffs(self.debuffs, hasTarget and self.unitTag or nil, now, target ~= nil and settings.targetShowDebuffs, false)
    end
    if self.debuffs.height > 0 then
        AnchorControl(self.debuffs.control, TOPLEFT, panel, self.padding, (y + 3) * heightScale)
        y = y + self.debuffs.height + 7
    end
    self.naturalHeight = math.max(self.headerHeight, y + 4) * heightScale
    local height = self.dockedHeight or self.naturalHeight
    if panel:GetHeight() ~= height then panel:SetHeight(height) end
end

function indicatorLayout.target:Refresh(now, refreshDebuffs)
    local unit = self.unitTag
    if not ticking or not settings.showTargetInfo or playerLayout:PanelHidden("target")
        or not playerLayout:ShowsForCombat(settings.targetInfoCombatVisibility) then
        self.hasLiveTarget = false
        if not settings.showTargetInfo then self:Forget() end
        self.control:SetHidden(true)
        return
    end

    local name = DoesUnitExist(unit) and UnitName(unit) or ""
    local hasUnit = name ~= ""
    local hasTarget = hasUnit and (settings.targetInfoFilter == "all" or self:Accepts(GetUnitReaction(unit), IsUnitPlayer(unit)))
    local target = self.lastTarget
    local timeout = settings.targetMemorySeconds
    local discard = not hasTarget and target and (hasUnit or not settings.targetRememberLast
        or not self:Accepts(target.reaction, target.isPlayer) or timeout > 0 and now - target.seen >= timeout)
    if discard then
        self:Forget()
        target = nil
        refreshDebuffs = true
    end
    self.hasLiveTarget = hasTarget
    if not hasTarget and (hasUnit or not target and not settings.targetShowEmpty) then
        self.hasTarget = false
        self.control:SetHidden(true)
        return
    end
    refreshDebuffs = refreshDebuffs or self.hasTarget ~= hasTarget
    if hasTarget then
        target = target or {}
        self.lastTarget = target
        refreshDebuffs = refreshDebuffs or target.rawName ~= name
        target.rawName, target.seen = name, now
        local level = UnitLevelText(unit)
        target.health, target.maximum = ReadPower(unit, POWER_HEALTH)
        target.shield = math.max(0, ReadShield(unit))
        local marker = GetUnitTargetMarkerType(unit)
        if marker and marker ~= TARGET_MARKER_TYPE_NONE then
            local icon = ZO_GetPlatformTargetMarkerIcon(marker)
            if icon and icon ~= "" then name = zo_iconFormat(icon, 16, 16) .. " " .. name end
        end
        target.markerName, target.level = name, level
        if refreshDebuffs then self:ReadDetails(target) end
    end
    local health, maximum, shield = 0, 0, 0
    if target then health, maximum, shield = target.health, target.maximum, target.shield end
    local displayName = "No target"
    if target then
        local baseName = settings.targetShowMarker and target.markerName or target.rawName
        displayName = settings.targetShowLevel and target.level and (target.level .. "  " .. baseName) or baseName
    end
    self.name:SetText(displayName)
    self.health:SetText(self.showNumbers and maximum > 0 and (NumberText(health) .. " / " .. NumberText(maximum)) or "")
    local ratio = Ratio(health, maximum)
    self.percent:SetText(self.showPercent and maximum > 0 and PercentText(ratio) or "")
    local disposition = target and self.reactions[target.reaction]
    if self.showMeter then
        local color = settings.targetUseReactionHealthColor and disposition and disposition[2] or "red"
        local fill = color == "green" and self.friendlyHealthColor or ThemeColor(COLORS[color])
        SetMeter(self.meter, ratio, unpack(fill))
    end
    local showShield = settings.targetShowShield and self.showMeter and shield > 0 and maximum > 0
    self.shield:SetHidden(not showShield)
    if showShield then self.shield:SetWidth(math.max(1, self.meter.maxWidth * Ratio(shield, maximum))) end
    self:UpdateDetails(hasTarget, now, refreshDebuffs)
    self.control:SetHidden(false)
end

local function SetGroupMemberName(row, name, role, levelText, mode)
    if levelText then name = levelText .. "  " .. name end
    row.name.tooltip = nil
    local roleText = ""
    if mode or settings.showGroupRoles then
        local roleName = role and role ~= LFG_ROLE_INVALID and GetString("SI_LFGROLE", role)
        if roleName and roleName ~= "" then
            roleText = roleName
            row.name.tooltip = mode and roleName or "Role: " .. roleName
            if not mode then
                local icon = ZO_GetRoleIcon(role)
                if icon then name = zo_iconFormat(icon, 14, 14) .. " " .. name end
            end
        else
            roleText = "Role unassigned"
            row.name.tooltip = roleText
        end
    end
    row.roleName:SetText(roleText)
    row.roleName:SetHidden(mode or not settings.showGroupRoles)
    row.name:SetText(name)
end

function alertResize.UpdatePanel(view, active, now, growth, flashSpeed, color, instant)
    local target = active and (1 + growth / 100) or 1
    if instant then
        view.alertScaleTarget = target
        view.alertScaleStarted = nil
    elseif target ~= (view.alertScaleTarget or 1) then
        view.alertScaleTarget = target
        view.alertScaleFrom = view.alertScale
        view.alertScaleStarted = view.alertScale ~= target and now or nil
    end

    local scale = target
    if view.alertScaleStarted then
        local progress = Clamp((now - view.alertScaleStarted) / alertResize.duration, 0, 1)
        if progress < 1 then
            local eased = alertResize.Ease(progress)
            scale = view.alertScaleFrom + (target - view.alertScaleFrom) * eased
        else
            view.alertScaleStarted = nil
        end
    end
    if scale ~= view.alertScale then
        view.alertScale = scale
        view.card:SetScale(scale)
    end
    if active then
        view.alertStarted = view.alertStarted or now
        local cycles = (now - view.alertStarted) * flashSpeed / (100 * HEALTH_ALERT_PERIOD)
        local pulse = (1 + math.cos(2 * math.pi * cycles)) / 2
        local tint = 0.10 + 0.19 * pulse
        matrix.PaintPanel(view.background,
            {color.r * tint, color.g * tint, color.b * tint, ThemeColor(COLORS.panel)[4]},
            {color.r, color.g, color.b, 0.45 + 0.55 * pulse})
    elseif view.alertStarted then
        view.alertStarted = nil
        local colors = themedBackdrops[view.background]
        matrix.PaintPanel(view.background, ThemeColor(colors.center), ThemeColor(colors.edge))
    end
    return scale
end

function groupLayout.SizePlayerCard(row, mode)
    local contentHeight = groupLayout.CardHeight(mode)
    local height = contentHeight + groupLayout.PositionBuffStrip(row.buffs, row.card, contentHeight,
        groupLayout.ShowPartyBuffRow())
    local contentChanged = contentHeight ~= row.contentHeight
    row.contentHeight = contentHeight
    local heightChanged = height ~= row.cardHeight
    local _, paddingY = groupLayout.FramePadding()
    groupLayout.PadFrame(row.background, row.card)
    row.background:SetHeight(height + 2 * paddingY)
    local detailsY = mode and 25 or 30 + groupLayout.ShieldSpace()
    if heightChanged then
        row.cardHeight = height
        row.card:SetHeight(height)
    end
    if contentChanged or row.detailsAt ~= detailsY then
        row.detailsAt = detailsY
        row.details:SetHeight(contentHeight - detailsY)
        AnchorControl(row.details, TOPLEFT, row.card, 8, detailsY)
    end
    if heightChanged then row.control:SetHeight(height) end
end

local function UpdateGroupHealthAlert(row, lowHealth, now, instant)
    local mode = row.action and playerLayout:IsMode()
    alertResize.UpdatePanel(row, lowHealth, now, 0, settings.groupHealthAlertFlashSpeed, settings.groupHealthAlertColor, instant)
    groupLayout.SizePlayerCard(row, mode)
end

local function UpdatePlayerAttributeAlert(view, power, now, height, instant)
    if power and view.alertPower ~= power then view.alertStarted = now end
    view.alertPower = power
    local color = RESOURCE_ALERT_COLORS[power] or settings.playerHealthAlertColor
    local mode = view == resources and playerLayout:IsMode()
    if view.modeShieldTrack ~= mode then
        view.modeShieldTrack = mode
        if mode then
            view.shield.meter.flat.track:SetCenterColor(0.14, 0.22, 0.32, 1)
        else
            view.shield.meter.flat.track:SetCenterColor(0.09, 0.20, 0.14, 1)
        end
    end
    local scale = alertResize.UpdatePanel(view, power ~= nil, now,
        mode and 0 or settings.playerHealthAlertGrowth, settings.playerHealthAlertFlashSpeed, color, instant)
    view.alertHeight = height
    view.background:SetHidden(not mode and not power and activePalette == THEMES.woodland)
    view.card:SetHeight(height)
    local _, paddingY = playerLayout:AttributePadding()
    view.background:SetHeight(height + 2 * paddingY)
    view.control:SetHeight(height * scale)
    return scale
end

function playerLayout.ReadWarningRatio(power)
    local current, maximum = ReadPower(PLAYER, power)
    return maximum > 0 and Ratio(current, maximum) or nil
end

function playerLayout:LowResources(healthRatio, magickaRatio, staminaRatio)
    return settings.playerHealthAlerts and healthRatio and healthRatio < settings.playerHealthAlertThreshold / 100,
        settings.playerMagickaAlerts and magickaRatio and magickaRatio < settings.playerMagickaAlertThreshold / 100,
        settings.playerStaminaAlerts and staminaRatio and staminaRatio < settings.playerStaminaAlertThreshold / 100
end

local function SelectPlayerAlert(lowHealth, lowMagicka, lowStamina)
    if lowHealth then return POWER_HEALTH end
    if lowStamina and (not lowMagicka or settings.primaryStat == "stamina") then return POWER_STAMINA end
    if lowMagicka then return POWER_MAGICKA end
end

playerLayout.resourceWarning = { rowHeight = 28, padding = 10 }

function playerLayout.resourceWarning:Create()
    local panel = Backdrop(root, 1, 1, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(panel, 8, false)
    self.panel = panel
    self.foodLabel = Label(panel, 1, self.rowHeight, 0, 0, 16, COLORS.cooldownText, nil, true, true)
    self.rows = {
        Label(panel, 1, self.rowHeight, 0, 0, 16, COLORS.text, nil, true, true),
        Label(panel, 1, self.rowHeight, 0, 0, 16, COLORS.magicka, nil, true, true),
        Label(panel, 1, self.rowHeight, 0, 0, 16, COLORS.stamina, nil, true, true),
        self.foodLabel,
    }
    panel:SetHandler("OnUpdate", function(_, now)
        if self.healthSince and settings.playerHealthAlertFlashSpeed > 0 then self:Paint(now) end
        if self.foodSince then
            local pulse = (1 + math.cos(2 * math.pi * (now - self.foodSince))) / 2
            self.foodLabel:SetAlpha(0.45 + 0.55 * pulse)
        end
    end)
    self:Hide()
end

function playerLayout.resourceWarning:Hide()
    self.healthSince = nil
    self.foodSince = nil
    self.panel:SetHidden(true)
end

function playerLayout.resourceWarning:Paint(now)
    if not self.healthSince then
        matrix.PaintPanel(self.panel, ThemeColor(COLORS.panel), ThemeColor(COLORS.border))
        return
    end

    local color = settings.playerHealthAlertColor
    local frequency = math.min(2.5, 2 * settings.playerHealthAlertFlashSpeed / 100)
    local pulse = math.pow((1 + math.cos(2 * math.pi * (now - self.healthSince) * frequency)) / 2, 2)
    local tint = 0.07 + 0.48 * pulse
    matrix.PaintPanel(self.panel,
        {color.r * tint, color.g * tint, color.b * tint, 0.96},
        {color.r, color.g, color.b, 0.25 + 0.75 * pulse})
end

function playerLayout.resourceWarning:Update(now, health, magicka, stamina, mounted, foodMissing)
    if not (health or magicka or stamina or foodMissing) or IsUnitDead(PLAYER) then
        self:Hide()
        return
    end

    -- Match the left edge, top edge, and width of the marked area in the reference HUD.
    local screenWidth, screenHeight = root:GetWidth(), root:GetHeight()
    if screenWidth <= 0 or screenHeight <= 0 then
        self:Hide()
        return
    end
    local width = screenWidth * 0.10
    if self.screenWidth ~= screenWidth or self.screenHeight ~= screenHeight then
        self.screenWidth, self.screenHeight = screenWidth, screenHeight
        self.panel:SetWidth(width)
        AnchorControl(self.panel, TOPLEFT, root, screenWidth * 0.254, screenHeight * 0.305)
    end

    local messages = {
        health and "Low Health  " .. PercentText(health),
        magicka and "Low Magicka  " .. PercentText(magicka),
        stamina and (mounted and "Low Mount Stamina  " or "Low Stamina  ") .. PercentText(stamina),
        foodMissing and "Eat or Drink",
    }
    local visibleRows = 0
    for index, label in ipairs(self.rows) do
        local text = messages[index]
        label:SetHidden(not text)
        if text then
            local textWidth = width - 2 * self.padding
            if label:GetText() ~= text or label:GetWidth() ~= textWidth then
                label:SetWidth(textWidth)
                matrix.SetLabelSize(label, 16)
                label:SetText(text)
                local measured = label:GetTextWidth()
                if measured > textWidth then
                    matrix.SetLabelSize(label, math.max(1, math.floor(16 * textWidth / measured)))
                end
            end
            if label.warningRow ~= visibleRows then
                label.warningRow = visibleRows
                AnchorControl(label, TOPLEFT, self.panel, self.padding, self.padding + visibleRows * self.rowHeight)
            end
            visibleRows = visibleRows + 1
        end
    end

    self.healthSince = health and (self.healthSince or now) or nil
    if foodMissing and not self.foodSince then self.foodLabel:SetAlpha(1) end
    self.foodSince = foodMissing and (self.foodSince or now) or nil
    self.panel:SetHeight(2 * self.padding + visibleRows * self.rowHeight)
    self:Paint(now)
    self.panel:SetHidden(false)
end

local function SetSettingsButtonText(reference, text)
    local control = _G[reference]
    if control and control.button then control.button:SetText(text) end
end

local function CreatePreviewWindow(container, width, height, onHide)
    container:SetResizeToFitDescendents(false)
    container:SetHeight(0)
    container:SetHandler("OnEffectivelyHidden", onHide)
    local window = Control(container, CT_CONTROL, width, height, 0, 0)
    AnchorControl(window, TOP, container, 0, 4)
    window:SetHidden(true)
    return window
end

local function StopSkillPreview()
    if not skillPreview or not skillPreview.started then return end
    EVENT_MANAGER:UnregisterForUpdate(skillMotion.previewUpdate)
    skillPreview.started = nil
    skillPreview.motion = nil
    skillMotion.SetScale(skillPreview.slot, 1)
    skillPreviewWindow:SetHidden(true)
    skillPreview.container:SetHeight(0)
    SetSettingsButtonText(skillMotion.previewButton, "Preview duration bar")
end

local function UpdateSkillPreview()
    local preview = skillPreview
    if not preview or not preview.started then return end
    if preview.container:IsControlHidden() then
        StopSkillPreview()
        return
    end

    local now = GetFrameTimeSeconds()
    local cycle = skillMotion.previewSeconds + settings.skillExpiryPulseSeconds + 0.5
    local elapsed = (now - preview.started) % cycle
    local remaining = math.max(0, skillMotion.previewSeconds - elapsed)
    local durationText = settings.showSkillDurations and remaining > 0 and skillMotion.CounterText(remaining * 1000, "s") or ""
    local durationRatio = settings.showSkillDurationBars and remaining / skillMotion.previewSeconds or 0
    local warning = remaining > 0 and remaining <= settings.skillDurationWarningSeconds
    UpdateSkillTimers(preview.slot, durationText, "", durationRatio, warning)
    skillMotion.Observe(preview.motion, remaining > 0, now)
    skillMotion.SetScale(preview.slot, skillMotion.ScaleAt(preview.motion, now))

    local peak = settings.animateSkillTiles and settings.skillExpiryIconScale / 100 or 1
    local size = ACTIVE_SLOT_SIZE * peak * math.min(1, playerLayout.widthRatio)
    local hudScale = settings.scale * settings.playerHeight / 10000
    local previewScale = math.min(hudScale, math.max(1, preview.container:GetWidth() - 8) / size, 72 / size)
    skillPreviewWindow:SetDimensions(size, size)
    skillPreviewWindow:SetScale(previewScale)
    skillPreviewWindow:SetAlpha(settings.opacity / 100)
    preview.container:SetHeight(size * previewScale + 8)
end

local function ToggleSkillPreview()
    if not skillPreview or skillPreview.container:IsControlHidden() then return end
    if skillPreview.started then
        StopSkillPreview()
        return
    end
    skillPreview.started = GetFrameTimeSeconds()
    skillPreview.motion = { active = false }
    UpdateSkillPreview()
    skillPreviewWindow:SetHidden(false)
    SetSettingsButtonText(skillMotion.previewButton, "Stop preview")
    EVENT_MANAGER:RegisterForUpdate(skillMotion.previewUpdate, 16, UpdateSkillPreview)
end

local function CreateSkillPreview(container)
    skillPreviewWindow = CreatePreviewWindow(container, ACTIVE_SLOT_SIZE, ACTIVE_SLOT_SIZE, StopSkillPreview)
    local slot = CreateSkillTile(skillPreviewWindow, 0, ACTIVE_SLOT_SIZE, COLORS.border)
    AnchorControl(slot.cell, CENTER, skillPreviewWindow, 0, 0)
    slot.frame:SetMouseEnabled(false)
    slot.icon:SetTexture(RECALL_ICON)
    ApplySkillDurationBarAppearance(slot.durationBar)
    skillPreview = { container = container, slot = slot }
end

local function StopGroupPreview()
    if not groupPreview or not groupPreview.started then return end
    EVENT_MANAGER:UnregisterForUpdate(GROUP_PREVIEW_UPDATE)
    groupPreview.started = nil
    UpdateGroupHealthAlert(groupPreview.row, false, GetFrameTimeSeconds(), true)
    groupPreviewWindow:SetHidden(true)
    groupPreview.container:SetHeight(0)
    SetSettingsButtonText(GROUP_PREVIEW_BUTTON, "Preview alert")
end

local function UpdateGroupPreview()
    local preview = groupPreview
    if not preview or not preview.started then return end
    if preview.container:IsControlHidden() or not settings.groupHealthAlerts then
        StopGroupPreview()
        return
    end

    local now = GetFrameTimeSeconds()
    local lowHealth = now - preview.started >= 1
    local ratio = lowHealth and math.floor(settings.groupHealthAlertThreshold * 0.75) / 100 or 1
    local row = preview.row
    SetGroupMemberName(row, "Sample healer", LFG_ROLE_HEAL, settings.showGroupLevels and "CP 1,260")
    row.percent:SetText(settings.groupPercent and PercentText(ratio) or "")
    row.className:SetText(settings.showGroupClasses and "Templar" or "")
    row.maximum:SetText(settings.groupMax and "Max " .. NumberText(30000) or "")
    row.shield.control:SetHidden(not settings.showGroupShield)
    if settings.showGroupShield then SetShield(row.shield, 0, 30000) end
    groupLayout.SetHealth(row.health, ratio)

    UpdateGroupHealthAlert(row, lowHealth, now)
    local paddingX, paddingY = groupLayout.FramePadding()
    local cardWidth = (GROUP_CARD_WIDTH + 2 * paddingX) * groupLayout.widthRatio
    local groupScale = settings.scale * settings.groupHeight / 10000
    local previewScale = math.min(groupScale, math.max(1, preview.container:GetWidth() - 8) / cardWidth)
    local height = row.cardHeight + 2 * paddingY
    AnchorControl(row.control, TOPLEFT, groupPreviewWindow, paddingX, paddingY)
    groupPreviewWindow:SetScale(previewScale)
    groupPreviewWindow:SetAlpha(settings.opacity / 100)
    groupPreviewWindow:SetDimensions(cardWidth, height)
    preview.container:SetHeight(height * previewScale + 8)
end

local function ToggleGroupPreview()
    if not groupPreview or groupPreview.container:IsControlHidden() or not settings.groupHealthAlerts then return end
    if groupPreview.started then
        StopGroupPreview()
        return
    end
    groupPreview.started = GetFrameTimeSeconds()
    UpdateGroupPreview()
    groupPreviewWindow:SetHidden(false)
    SetSettingsButtonText(GROUP_PREVIEW_BUTTON, "Stop preview")
    EVENT_MANAGER:RegisterForUpdate(GROUP_PREVIEW_UPDATE, 16, UpdateGroupPreview)
end

local function CreateGroupPreview(container)
    groupPreviewWindow = CreatePreviewWindow(container, GROUP_CARD_WIDTH, groupLayout.CardHeight(), StopGroupPreview)
    local row = CreateGroupRow(groupPreviewWindow)
    row.buffs.control:SetHidden(true)
    groupPreview = { container = container, row = row }
end

local function StopPlayerAlertPreview()
    if not playerAlertPreview or not playerAlertPreview.started then return end
    EVENT_MANAGER:UnregisterForUpdate(PLAYER_ALERT_PREVIEW_UPDATE)
    playerAlertPreview.started = nil
    UpdatePlayerAttributeAlert(playerAlertPreview.view, nil, GetFrameTimeSeconds(),
        RESOURCE_PANEL_HEIGHT * playerLayout.attributeHeightScale, true)
    playerAlertPreviewWindow:SetHidden(true)
    playerAlertPreview.container:SetHeight(0)
    SetSettingsButtonText(PLAYER_ALERT_PREVIEW_BUTTON, "Preview player alert")
end

local function UpdatePlayerAlertPreview()
    local preview = playerAlertPreview
    if not preview or not preview.started then return end
    if preview.container:IsControlHidden() or not settings.playerHealthAlerts then
        StopPlayerAlertPreview()
        return
    end

    local now = GetFrameTimeSeconds()
    local lowHealth = now - preview.started >= 1
    local ratio = lowHealth and math.floor(settings.playerHealthAlertThreshold * 0.75) / 100 or 1
    local paddingX, paddingY = playerLayout:AttributePadding()
    local width = (ResizeAttributeLayout(preview.view) + 2 * paddingX) * playerLayout.widthRatio
    local height = UpdateAttributes(preview.view, 50, now, ratio)
    local alertScale = UpdatePlayerAttributeAlert(preview.view, lowHealth and POWER_HEALTH or nil, now, height)
    local maxWidth = width * (1 + settings.playerHealthAlertGrowth / 100)
    local hudScale = settings.scale * settings.playerHeight / 10000
    local previewScale = math.min(hudScale, math.max(1, preview.container:GetWidth() - 8) / maxWidth)
    local scaledHeight = (height + 2 * paddingY) * alertScale
    AnchorControl(preview.view.control, TOP, playerAlertPreviewWindow, 0, paddingY * alertScale)
    playerAlertPreviewWindow:SetDimensions(width * alertScale, scaledHeight)
    playerAlertPreviewWindow:SetScale(previewScale)
    playerAlertPreviewWindow:SetAlpha(settings.opacity / 100)
    preview.container:SetHeight(scaledHeight * previewScale + 8)
end

local function TogglePlayerAlertPreview()
    if not playerAlertPreview or playerAlertPreview.container:IsControlHidden() or not settings.playerHealthAlerts then return end
    if playerAlertPreview.started then
        StopPlayerAlertPreview()
        return
    end
    playerAlertPreview.started = GetFrameTimeSeconds()
    UpdatePlayerAlertPreview()
    playerAlertPreviewWindow:SetHidden(false)
    SetSettingsButtonText(PLAYER_ALERT_PREVIEW_BUTTON, "Stop preview")
    EVENT_MANAGER:RegisterForUpdate(PLAYER_ALERT_PREVIEW_UPDATE, 16, UpdatePlayerAlertPreview)
end

local function CreatePlayerAlertPreview(container)
    local paddingX, paddingY = playerLayout:AttributePadding()
    local width = ResourceLayoutWidth(HealthSectionWidth()) + 2 * paddingX
    local height = RESOURCE_PANEL_HEIGHT * playerLayout.attributeHeightScale + 2 * paddingY
    playerAlertPreviewWindow = CreatePreviewWindow(container, width, height, StopPlayerAlertPreview)
    playerAlertPreview = { container = container, view = CreateAttributePanel(playerAlertPreviewWindow) }
end

function matrix.PositionCompanion(row)
    local isMatrix = activePalette == THEMES.matrix
    local _, paddingY = groupLayout.FramePadding()
    groupLayout.PadFrame(row.background, row.control)
    row.background:SetHeight(row.cardHeight + 2 * paddingY)
    AnchorControl(row.label, TOPLEFT, row.control, 8, isMatrix and 3 or 34)
    AnchorControl(row.name, TOPLEFT, row.control, 8, isMatrix and 17 or 4)
    AnchorControl(row.percent, TOPLEFT, row.control, 154, isMatrix and 17 or 4)
    AnchorControl(row.health.track.control, TOPLEFT, row.control, 8, isMatrix and 37 or 24)
    AnchorControl(row.maximum, TOPLEFT, row.control, 126, isMatrix and 3 or 34)
end

function groupLayout.CreateCompanionRow()
    local height = 52
    local control = Control(groupWindow, CT_CONTROL, GROUP_CARD_WIDTH, height, 0, 0)
    local layout, bounds = {widthRatio = groupLayout.widthRatio, controls = {}}, controlLayout[control]
    groupLayout.controls[control] = nil
    bounds.layout, layout.controls[control] = layout, bounds
    local background = Backdrop(control, GROUP_CARD_WIDTH, height, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(background)
    local label = Label(control, 114, 14, 8, 34, 11, COLORS.gold, TEXT_ALIGN_LEFT, true, true)
    matrix.Caption(label, "Companion")
    local shieldControl = Control(control, CT_CONTROL, 200, 21, 8, 51)
    local shieldTitle = Label(shieldControl, 70, 14, 0, 5, 10, COLORS.muted)
    shieldTitle:SetText("Shield")
    shieldControl:SetHidden(true)
    local shield = {
        control = shieldControl,
        meter = groupLayout.CreateMeter(shieldControl, 5, 0, 0, true),
        value = Label(shieldControl, 70, 14, 130, 5, 11, COLORS.text, TEXT_ALIGN_RIGHT),
    }
    local row = {
        control = control, background = background, cardHeight = height, label = label, shield = shield, layout = layout,
        name = Label(control, 147, 17, 8, 4, 13, COLORS.text, nil, true),
        percent = Label(control, 54, 17, 154, 4, 11, COLORS.text, TEXT_ALIGN_RIGHT, false, true),
        health = groupLayout.CreateMeter(control, 7, 8, 24),
        maximum = Label(control, 82, 14, 126, 34, 11, COLORS.muted, TEXT_ALIGN_RIGHT, false, true),
        buffs = CreateBuffs(control, 7, groupLayout.buffSize, 200, 8, height),
    }
    matrix.PositionCompanion(row)
    local panels = playerLayout.panels
    local function Redraw() groupLayout:PositionFrames() end
    local target = panels:OffsetTarget(background, {x = "companionOffsetX", y = "companionOffsetY"},
        Redraw, groupWindow, groupLayout)
    panels:EnableResize(target, "companion", Redraw)
    target.related = groupLayout.dragTarget
    local function MoveTarget()
        return groupLayout.size > 0 and groupLayout.dragTarget or target
    end
    panels:Bind(background, MoveTarget)
    panels:Bind(control, MoveTarget)
    panels:AddCorners(background)
    return row
end

function groupLayout:SizeCompanion(row)
    local mode = playerLayout:IsMode()
    local progress = mode and playerLayout.mode.progress or 0
    local regularHeight = not mode and settings.showCompanionShield and 74 or 52
    local inParty = not mode and self.size > 0
    local contentHeight = inParty and self.CardHeight(mode)
        or playerLayout.mode.Mix(regularHeight, self.combatHeight, progress)
    local showBuffs = inParty and self.ShowPartyBuffRow() or (not inParty and settings.showCompanionBuffs)
    local buffTop = contentHeight
    if showBuffs then
        local labelBottom = controlLayout[row.label].y + row.label:GetHeight()
        if mode then
            local nameTop = activePalette == THEMES.matrix and 17 or 4
            local textBottom = math.max(labelBottom, nameTop + row.name:GetHeight())
            local metersBottom = self.combatMetersTop + self.combatMetersHeight
            -- Clear the bars before they fade in, and keep the row below them until they fade out.
            local metersProgress = Clamp(progress / self.companionMeterFadeStart, 0, 1)
            buffTop = playerLayout.mode.Mix(textBottom, metersBottom, metersProgress) + 2
        else
            local meter = settings.showCompanionShield and row.shield.control or row.health.track.control
            buffTop = math.max(labelBottom, controlLayout[meter].y + meter:GetHeight()) + 2
        end
    end
    local frameContentHeight = inParty and contentHeight or buffTop
    local height = frameContentHeight + self.PositionBuffStrip(row.buffs, row.control, buffTop, showBuffs)
    row.contentHeight = contentHeight
    if height == row.cardHeight then return end
    row.cardHeight = height
    row.control:SetHeight(height)
    local _, paddingY = self.FramePadding()
    row.background:SetHeight(height + 2 * paddingY)
end

function groupLayout:UpdateCompanion(ownTag, now, refreshBuffs)
    local unit
    if settings.showCompanion then
        local groupTag = ownTag and ownTag ~= "" and GetCompanionUnitTagByGroupUnitTag(ownTag)
        if groupTag and DoesUnitExist(groupTag) then
            unit = groupTag
        elseif DoesUnitExist("companion") then
            unit = "companion"
        end
    end
    local current, maximum = 0, 0
    if unit then current, maximum = ReadPower(unit, POWER_HEALTH) end
    local visible = settings.showCompanion and (maximum > 0 or settings.showAwayCompanion and (unit ~= nil or HasActiveCompanion()))
    self.companionVisible = visible
    if not visible then
        if self.companion then
            self.companion.control:SetHidden(true)
            self.companion.buffUnit = nil
            UpdateBuffs(self.companion.buffs, nil, now, false)
        end
        return
    end
    if not self.companion then self.companion = self.CreateCompanionRow() end
    local row = self.companion
    local mode = playerLayout:IsMode()
    if row.modeLayout ~= mode then
        row.modeLayout = mode
        SetLayoutWidth(row.name, mode and 200 or 147)
        if not mode then
            matrix.PositionCompanion(row)
            row.label:SetAlpha(1)
            row.label:SetHidden(false)
        end
    end
    local buffUnit = settings.showCompanionBuffs and maximum > 0 and unit or nil
    if refreshBuffs or row.buffUnit ~= buffUnit then
        UpdateBuffs(row.buffs, buffUnit, now, buffUnit ~= nil)
        row.buffUnit = buffUnit
    end
    self:SizeCompanion(row)
    row.control:SetHidden(false)
    row.shield.control:SetHidden(mode or not settings.showCompanionShield)

    local ratio = Ratio(current, maximum)
    local name = unit and GetUnitName(unit)
    if not name or name == "" then
        local companionId = GetActiveCompanionDefId()
        if companionId and companionId > 0 then name = GetCompanionName(companionId) end
    end
    row.name:SetText(name and name ~= "" and zo_strformat(SI_UNIT_NAME, name) or "Companion")
    row.percent:SetText(maximum > 0 and (settings.showCompanionPercent and PercentText(ratio) or "") or "Away")
    row.maximum:SetText(settings.showCompanionMaxHealth and maximum > 0 and "Max " .. NumberText(maximum) or "")
    row.maximum:SetHidden(mode)
    row.percent:SetHidden(mode)
    row.health.track.control:SetHidden(mode)
    if mode then
        if not row.combatMeters then row.combatMeters = self.CreateCombatMeters(row.control) end
        self.UpdateCombatMeters(row, maximum > 0 and unit, current, maximum)
    else
        if row.combatMeters then row.combatMeters.control:SetHidden(true) end
        self.SetHealth(row.health, ratio)
        if settings.showCompanionShield then
            SetShield(row.shield, maximum > 0 and ReadShield(unit) or nil, maximum)
        end
    end
end

function groupLayout.QueueRandomNormalDungeon()
    local status = GetActivityFinderStatus()
    if IsCurrentlySearchingForGroup() or status == ACTIVITY_FINDER_STATUS_QUEUED
        or status == ACTIVITY_FINDER_STATUS_READY_CHECK or status == ACTIVITY_FINDER_STATUS_FORMING_GROUP then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "You already have an Activity Finder request in progress.")
        return
    end
    if not IsUnitSoloOrGroupLeader(PLAYER) then
        ZO_AlertEvent(EVENT_ACTIVITY_QUEUE_RESULT, ACTIVITY_QUEUE_RESULT_NOT_GROUP_LEADER)
        return
    end

    local randomSet
    for index = 1, GetNumActivitySetsByType(LFG_ACTIVITY_DUNGEON) do
        local setId = GetActivitySetIdByTypeAndIndex(LFG_ACTIVITY_DUNGEON, index)
        if setId > 0 and GetNumActivitySetActivities(setId) > 0 then
            randomSet = randomSet or setId
            if DoesActivitySetHaveRewardData(setId) then
                randomSet = setId
                break
            end
        end
    end
    if not randomSet then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "Random Normal Dungeon is unavailable.")
        return
    end

    ClearActivityFinderSearch()
    AddActivityFinderSetSearchEntry(randomSet)
    local result = StartActivityFinderSearch()
    if result ~= ACTIVITY_QUEUE_RESULT_SUCCESS then ZO_AlertEvent(EVENT_ACTIVITY_QUEUE_RESULT, result) end
end

function groupLayout:ActivateQueueCommand()
    if self.dungeonReadyCheck then
        self:RespondToDungeonReadyCheck(true)
        return
    end
    if self.waitingForQueue then
        if GetActivityFinderStatus() == ACTIVITY_FINDER_STATUS_QUEUED and IsUnitSoloOrGroupLeader(PLAYER) then
            ZO_Dialogs_ShowPlatformDialog("LFG_LEAVE_QUEUE_CONFIRMATION")
        end
        return
    end
    self.QueueRandomNormalDungeon()
end

function groupLayout.DungeonReadyCheckTime()
    if not HasLFGReadyCheckNotification() or HasAcceptedLFGReadyCheck() then return end
    local activityType, _, seconds = GetLFGReadyCheckNotificationInfo()
    if activityType == LFG_ACTIVITY_DUNGEON or activityType == LFG_ACTIVITY_MASTER_DUNGEON then return seconds end
end

function groupLayout:RespondToDungeonReadyCheck(accept)
    local seconds = self.DungeonReadyCheckTime()
    local now = GetFrameTimeMilliseconds()
    if not self.dungeonReadyCheck or not seconds or seconds <= 0 or now < (self.readyResponseUntil or 0) then return end
    self.readyResponseUntil = now + 1000
    if accept then
        AcceptLFGReadyCheckNotification()
    else
        DeclineLFGReadyCheckNotification()
    end
    self:UpdateQueueCommand()
end

function groupLayout:UpdateQueueCommand()
    local status = GetActivityFinderStatus()
    local seconds = self.DungeonReadyCheckTime()
    local dungeonReady = seconds ~= nil
    local waiting = not dungeonReady and status == ACTIVITY_FINDER_STATUS_QUEUED
    local ready = status == ACTIVITY_FINDER_STATUS_READY_CHECK
    local forming = status == ACTIVITY_FINDER_STATUS_FORMING_GROUP
    local text, enabled, timer
    if dungeonReady then
        text = "Accept"
        enabled = seconds > 0 and GetFrameTimeMilliseconds() >= (self.readyResponseUntil or 0)
        timer = string.format("%ds left", math.max(0, seconds))
    elseif waiting then
        text, enabled = "Leave Queue", IsUnitSoloOrGroupLeader(PLAYER)
        local startMs = GetLFGSearchTimes()
        local elapsed = startMs and startMs > 0 and math.max(0, GetFrameTimeMilliseconds() - startMs) or 0
        timer = "Wait " .. ZO_FormatTimeMilliseconds(elapsed, TIME_FORMAT_STYLE_COLONS, TIME_FORMAT_PRECISION_TWELVE_HOUR)
    elseif ready then
        text, enabled = HasAcceptedLFGReadyCheck() and "Accepted" or "Ready Check", false
    else
        text, enabled = forming and "Forming Group" or "Queue Random Normal Dungeon", not forming
    end
    if self.commandLabel:GetText() ~= text then self.commandLabel:SetText(text) end
    self.commandButton:SetEnabled(enabled)
    self.commandDecline:SetEnabled(dungeonReady and enabled)
    if self.dungeonReadyCheck ~= dungeonReady then
        self.commandDecline:SetHidden(not dungeonReady)
        self.commandWait:ClearAnchors()
        self.commandWait:SetAnchor(LEFT, dungeonReady and self.commandDecline or self.commandButton, RIGHT, self.commandGap, 0)
    end
    self.dungeonReadyCheck = dungeonReady
    self.waitingForQueue = waiting
    if not dungeonReady then self.readyResponseUntil = nil end
    self.commandWait:SetHidden(timer == nil)
    if timer and self.commandWait:GetText() ~= timer then self.commandWait:SetText(timer) end
end

function groupLayout.ShareTrackedQuest()
    if not IsUnitGrouped(PLAYER) then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "Join a group to share a quest.")
        return
    end
    local questIndex = QUEST_JOURNAL_MANAGER:GetFocusedQuestIndex()
    if not questIndex or not IsValidQuestIndex(questIndex) then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "Track a quest to share it with your group.")
        return
    end
    if not GetIsQuestSharable(questIndex) then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "Your tracked quest can't be shared.")
        return
    end
    QUEST_JOURNAL_MANAGER:ShareQuest(questIndex)
end

function groupLayout:CreateCommands()
    local paddingY, spacing = 10, 6
    local titleHeight, buttonHeight = 15, 21
    local buttonY = paddingY + titleHeight + spacing
    self.commandGap = 10
    self.commandsHeight = buttonY + buttonHeight * 2 + spacing + paddingY
    local panel = Backdrop(groupWindow, GROUP_CARD_WIDTH, self.commandsHeight, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(panel)
    -- Keep the insets and button clear of the group grid's horizontal scaling.
    local content = WM:CreateControl(nil, panel, CT_CONTROL)
    content:SetAnchorFill(panel)
    local title = Label(content, 200, titleHeight, self.commandInset, paddingY, 12, COLORS.gold, nil, true, true)
    matrix.Caption(title, "Group Commands")
    local button, label = CreateHudButton(content, 208, buttonHeight, self.commandInset, buttonY,
        function() self:ActivateQueueCommand() end, {stretch = true})
    label:SetText("Queue Random Normal Dungeon")
    local decline, declineLabel = CreateHudButton(content, 70, buttonHeight, 0, 0,
        function() self:RespondToDungeonReadyCheck(false) end, {stretch = true, border = COLORS.red})
    declineLabel:SetText("Decline")
    decline:ClearAnchors()
    decline:SetAnchor(LEFT, button, RIGHT, self.commandGap, 0)
    decline:SetHidden(true)
    local wait = Label(content, 100, buttonHeight, 0, 0, 11, COLORS.text, nil, true, true)
    wait:SetHidden(true)
    local share, shareLabel = CreateHudButton(content, 150, buttonHeight, self.commandInset, buttonY + buttonHeight + spacing,
        self.ShareTrackedQuest, {stretch = true})
    shareLabel:SetText("Share Tracked Quest")
    self.commands, self.commandContent, self.commandTitle, self.commandButton, self.commandLabel = panel, content, title, button, label
    self.commandWait, self.commandDecline = wait, decline
    self.commandShare, self.commandShareLabel = share, shareLabel
    self.groupBounds = WM:CreateControl(nil, groupWindow, CT_CONTROL)
    self.groupBounds:SetHidden(true)
end

function groupLayout:LayoutCommands(width, height)
    local buttonWidth = math.ceil(self.commandLabel:GetTextWidth()) + 20
    local shareWidth = math.ceil(self.commandShareLabel:GetTextWidth()) + 20
    local showTimer = self.waitingForQueue or self.dungeonReadyCheck
    local waitWidth = showTimer and (math.ceil(self.commandWait:GetTextWidth()) + 2) or 0
    local rowWidth = buttonWidth + (showTimer and self.commandGap + waitWidth or 0)
    if self.dungeonReadyCheck then rowWidth = rowWidth + self.commandGap + self.commandDecline:GetWidth() end
    local scale = math.min(1, height / self.commandsHeight, width / (math.max(rowWidth, shareWidth) + self.commandInset * 2))
    self.commandContent:SetScale(scale)
    self.commandTitle:SetWidth(width / scale - self.commandInset * 2)
    self.commandButton:SetWidth(buttonWidth)
    self.commandShare:SetWidth(shareWidth)
    if showTimer then self.commandWait:SetWidth(waitWidth) end
end

function groupLayout:TopOffset()
    if not playerLayout:IsMode() then return settings.groupTop end
    local _, insetY = playerLayout.HudEdgeInset()
    local monitor = playerLayout.performanceMonitor.control
    if not monitor:IsHidden() then
        local height = monitor:GetBottom() - monitor:GetTop()
        if height <= 0 then height = monitor:GetHeight() * monitor:GetScale() end
        return insetY + height + insetY
    end
    return insetY
end

function groupLayout:ChatHeightLimit()
    local _, insetY = playerLayout.HudEdgeInset()
    local _, paddingY = self.FramePadding()
    local commandsHeight = Clamp(playerLayout.editor:Get("commandsHeight", false, self.commandsHeight * self:ConfiguredScale()),
        28, math.max(28, root:GetHeight() * 0.15))
    local groupSpace = commandsHeight + GROUP_HEADING_HEIGHT + GROUP_CARD_HEIGHT + 2 * paddingY
        + (GROUP_ROWS_PER_COLUMN + 2) * insetY
    return math.max(1, root:GetHeight() - self:TopOffset() - groupSpace - insetY)
end

function groupLayout:AnchorWindow()
    if playerLayout:IsMode() then
        -- Both panels use viewport coordinates so hiding or resizing Performance cannot invalidate the Group anchor.
        playerLayout:PositionPerformanceMonitor()
        local x, top = playerLayout.HudEdgeInset(), self:TopOffset()
        playerLayout:AnchorPanelAt(groupWindow, root, {point = TOPLEFT, x = x, y = top})
        return top
    else
        playerLayout:AnchorPanelAt(groupWindow, root, {point = TOPLEFT, x = settings.groupLeft, y = settings.groupTop})
    end
end

function groupLayout:ConfiguredScale()
    local panels = playerLayout.panels
    return settings.scale * settings.groupHeight / 10000 * panels:ModeScale() * panels:Scale("group")
end

function groupLayout:SetWidthRatio(widthRatio)
    if self.widthRatio == widthRatio then return end
    self.widthRatio = widthRatio
    for control, bounds in pairs(self.controls) do ResizeControlWidth(control, bounds) end
end

function groupLayout:PositionDockedFrames()
    local editor = playerLayout.editor
    local width, top = playerLayout:SideColumnWidth(), self:AnchorWindow()
    local _, gap = playerLayout.HudEdgeInset()
    local paddingX, paddingY = self.FramePadding()
    local baseWidth = GROUP_CARD_WIDTH + 2 * paddingX
    local scale = self:ConfiguredScale()
    local chat = not playerLayout:PanelHidden("chat") and matrix.VisibleChatFrame()
    local chatTop = chat and (chat:GetTop() - root:GetTop()) or root:GetHeight() - gap
    local available = math.max(1, chatTop - top - gap)
    local commandsHeight = Clamp(editor:Get("commandsHeight", false, self.commandsHeight * scale), 28,
        math.max(28, math.min(available, root:GetHeight() * 0.15)))
    groupWindow:SetHidden(false)
    groupWindow:SetScale(1)
    self.commands:SetHidden(playerLayout:PanelHidden("commands"))
    self.commands:SetHeight(commandsHeight)
    self:LayoutCommands(width, commandsHeight)

    local y = commandsHeight
    if self.companionVisible then
        local row = self.companion
        local baseHeight = row.cardHeight + 2 * paddingY
        local height = Clamp(editor:Get("companionHeight", false, baseHeight * scale), 24,
            math.max(24, math.min(root:GetHeight() * 0.2, available - y - gap - (self.size > 0 and 36 or 0))))
        local companionScale = height / baseHeight
        self.SetWidthRatio(row.layout, width / (baseWidth * companionScale))
        row.control:SetScale(companionScale)
        row.control:SetHidden(playerLayout:PanelHidden("companion"))
        y = y + gap
        AnchorControl(row.control, TOPLEFT, groupWindow, paddingX * companionScale, y + paddingY * companionScale)
        row.x, row.y = nil, nil
        y = y + height
    end

    local heading = self.size > 0 and settings.showGroupHeading
        and GROUP_HEADING_HEIGHT * (1 - playerLayout.mode.progress) or 0
    local naturalHeight = heading
    for index = 1, self.size do naturalHeight = naturalHeight + groupRows[index].cardHeight + 2 * paddingY end
    local room = math.min(available - y - gap, editor:Get("groupHeight", false, available))
    local showGroup = self.size > 0 and not playerLayout:PanelHidden("group") and room > (self.size - 1) * gap
    groupHeading:SetHidden(not showGroup or heading == 0)
    groupHeading:SetAlpha(heading / GROUP_HEADING_HEIGHT)
    self.groupBounds:SetHidden(not showGroup)
    if showGroup then
        scale = math.min(scale, (room - (self.size - 1) * gap) / naturalHeight)
        y = y + gap
        self.groupBounds:SetDimensions(width, naturalHeight * scale + (self.size - 1) * gap)
        AnchorControl(self.groupBounds, TOPLEFT, groupWindow, 0, y)
        self:SetWidthRatio(width / (baseWidth * scale))
        groupHeading:SetScale(scale)
        AnchorControl(groupHeading, TOPLEFT, groupWindow, 0, y)
        y = y + heading * scale
        for index = 1, self.size do
            local row = groupRows[index]
            row.control:SetHidden(false)
            row.control:SetScale(scale)
            AnchorControl(row.control, TOPLEFT, groupWindow, paddingX * scale, y + paddingY * scale)
            row.x, row.y = nil, nil
            y = y + (row.cardHeight + 2 * paddingY) * scale + (index < self.size and gap or 0)
        end
    else
        self:SetWidthRatio(width / baseWidth)
        for index = 1, self.size do groupRows[index].control:SetHidden(true) end
    end
    local commandWidth = width / self.widthRatio
    if controlLayout[self.commands].width ~= commandWidth then SetLayoutWidth(self.commands, commandWidth) end
    groupWindow:SetDimensions(width, y)
end

function groupLayout:PositionFrames()
    if playerLayout:IsMode() then self:PositionDockedFrames(); return end
    self.groupBounds:SetHidden(true)
    self.commands:SetHeight(self.commandsHeight)
    groupHeading:SetScale(1)
    local headingHeight = self.size > 0 and settings.showGroupHeading and GROUP_HEADING_HEIGHT or 0
    groupHeading:SetHidden(headingHeight == 0)
    groupHeading:SetAlpha(headingHeight / GROUP_HEADING_HEIGHT)
    local rowCount = self.size + (self.companionVisible and 1 or 0)
    if rowCount == 0 and not (self.waitingForQueue or self.dungeonReadyCheck) then
        groupWindow:SetHidden(true)
        return
    end
    local companionFirst = self.companionVisible and settings.companionPlacement ~= "last"
    local companionIndex = self.companionVisible and (companionFirst and 1 or rowCount)
    local rowsPerColumn = settings.groupRowsPerColumn
    local paddingX, paddingY = self.FramePadding()
    local baseWidth = GROUP_CARD_WIDTH + 2 * paddingX
    local scale = self:ConfiguredScale()
    local gap = playerLayout.panels:PanelGap()
    local freeCompanion = self.size == 0 and self.companionVisible
    local soloScale = freeCompanion and playerLayout.panels:Scale("companion") or 1
    local soloOffsetY = freeCompanion and math.max(0, settings.companionOffsetY) or 0
    local contentTop = self.commandsHeight + headingHeight

    local function RowAt(index)
        if index == companionIndex then return self.companion, soloScale end
        return groupRows[index - (companionFirst and 1 or 0)], 1
    end

    groupWindow:SetHidden(false)
    local widthRatio = settings.groupWidth / settings.groupHeight
    self:SetWidthRatio(widthRatio)
    if self.companionVisible then self.SetWidthRatio(self.companion.layout, widthRatio) end
    if groupWindow:GetScale() ~= scale then groupWindow:SetScale(scale) end

    local rowGap = gap / scale
    local firstY = contentTop + rowGap
    local columnGap = rowGap / widthRatio
    local headingY = self.commandsHeight + rowGap
    local columnX, columnWidth, rowY, totalHeight = 0, 0, firstY, contentTop
    for index = 1, rowCount do
        if (index - 1) % rowsPerColumn == 0 then
            columnX = columnX + columnWidth
            columnWidth, rowY = 0, firstY
        end
        local row, rowScale = RowAt(index)
        if row.control:GetScale() ~= rowScale then row.control:SetScale(rowScale) end
        local rowX, cardY = columnX + paddingX * rowScale, rowY + paddingY * rowScale
        if freeCompanion then
            rowX = rowX + settings.companionOffsetX
            cardY = cardY + soloOffsetY
        end
        if row.x ~= rowX or row.y ~= cardY then
            AnchorControl(row.control, TOPLEFT, groupWindow, rowX, cardY)
            row.x, row.y = rowX, cardY
        end
        rowY = rowY + (row.cardHeight + 2 * paddingY) * rowScale + rowGap
        columnWidth = math.max(columnWidth, baseWidth * rowScale + columnGap)
        totalHeight = math.max(totalHeight, rowY + soloOffsetY - rowGap)
    end
    if controlLayout[groupHeading].y ~= headingY then AnchorControl(groupHeading, TOPLEFT, groupWindow, 0, headingY) end
    local width = rowCount > 0 and math.max(1, columnX + columnWidth - columnGap) or baseWidth
    if controlLayout[self.commands].width ~= width then SetLayoutWidth(self.commands, width) end
    self:LayoutCommands(width * widthRatio, self.commandsHeight)
    groupWindow:SetWidth(width * widthRatio)
    groupWindow:SetHeight(totalHeight)
end

function groupLayout:ReadMembers(rosterSize, ownTag)
    local members = self.members
    for index = #members, 1, -1 do members[index] = nil end
    if not settings.showGroup then return end
    local visibility = settings.groupMemberVisibility
    local sort = settings.groupMemberSort
    for index = 1, rosterSize do
        local tag = GetGroupUnitTagByIndex(index)
        if tag and tag ~= "" then
            local isLocal = tag == ownTag
            local leader = IsUnitGroupLeader(tag) == true
            local online = isLocal or IsUnitOnline(tag)
            local visible = visibility == "all" or online
                and (visibility ~= "area" or isLocal or IsGroupMemberInSameWorldAsPlayer(tag))
            if leader or (visible and (settings.showOwnGroupCard or not isLocal)) then
                local unit = isLocal and PLAYER or tag
                local account = GetUnitDisplayName(tag) or ""
                local name = settings.groupNameFormat == "account" and account ~= "" and account or UnitName(unit)
                members[#members + 1] = {
                    tag = tag, unit = unit, index = index, name = name, account = account,
                    leader = leader, role = GetGroupMemberSelectedRole(tag),
                    sortName = sort == "name" and zo_strlower(name) or nil,
                }
            end
        end
    end
    local rank = self.roleOrder
    table.sort(members, function(left, right)
        if left.leader ~= right.leader then return left.leader end
        if sort == "role" then
            local leftRank, rightRank = rank[left.role] or 4, rank[right.role] or 4
            if leftRank ~= rightRank then return leftRank < rightRank end
        end
        if sort == "name" and left.sortName ~= right.sortName then return left.sortName < right.sortName end
        return left.index < right.index
    end)
end

function groupLayout.PlainAccountName(name)
    return (name or ""):gsub("^@", "")
end

function groupLayout.UpdatePlayerDetails(row, member, account, online, nearby, className)
    local details, unit = row.playerDetails, member.unit
    account = groupLayout.PlainAccountName(account)
    if account == "" and unit == PLAYER then account = groupLayout.PlainAccountName(GetDisplayName()) end
    local character = UnitName(unit)
    local shownName = row.name:GetText()
    local alternateName = shownName == account and character or account
    local alliance = GetUnitAlliance(unit)
    local level, points = GetUnitLevel(unit), GetUnitChampionPoints(unit)
    local race = GetUnitRace(unit)
    local zone = GetUnitZone(unit)
    local title = GetUnitTitle(unit)
    local isLeader = settings.showGroupLeaderMark and member.leader
    local membership = isLeader and (unit == PLAYER and "You lead" or "Party leader")
        or (unit == PLAYER and "You" or (online and IsUnitFriend(unit) and "Friend" or ""))
    local status = nearby and "Nearby" or online and "Online away" or "Offline"
    local condition = ""
    if nearby then
        if IsUnitDead(unit) then
            condition = "Defeated"
        elseif IsUnitInCombat(unit) then
            condition = "In combat"
        elseif unit ~= PLAYER then
            condition = IsUnitInGroupSupportRange(unit) and "In support range" or "Out of range"
        end
    end

    details.secondaryName:SetText(alternateName ~= shownName and alternateName or "")
    details.membership:SetText(membership)
    details.className:SetText(className)
    details.role:SetText(row.roleName:GetText())
    details.race:SetText(race and race ~= "" and zo_strformat("<<C:1>>", race) or "")
    details.alliance:SetText(alliance and alliance > 0 and GetAllianceName(alliance) or "")
    details.level:SetText(settings.showGroupLevels and level and level > 0 and "Level " .. NumberText(level) or "")
    details.champion:SetText(settings.showGroupLevels and points and points > 0 and "Champion " .. NumberText(points) or "")
    details.zone:SetText(zone and zone ~= "" and zo_strformat(SI_UNIT_NAME, zone) or "")
    details.title:SetText(title and title ~= "" and zo_strformat(SI_UNIT_NAME, title) or "")
    details.status:SetText(status)
    details.condition:SetText(condition)

    local tooltip = {shownName}
    for _, label in ipairs({details.secondaryName, details.membership, details.className, details.role, details.race,
            details.alliance, details.level, details.champion, details.zone, details.title, details.status, details.condition}) do
        local value = label:GetText()
        if value ~= "" then tooltip[#tooltip + 1] = value end
    end
    if row.buffs.visible then
        tooltip[#tooltip + 1] = "Active buffs"
        for _, effect in ipairs(row.buffs.effects) do tooltip[#tooltip + 1] = effect.name end
    end
    row.detailsTooltip = table.concat(tooltip, "\n")
end

local function UpdateGroup(now, refreshBuffs)
    local mode = playerLayout:IsMode() == true
    local inCombat = mode and playerLayout.mode.target == 1
    local rosterSize = GetGroupSize()
    local ownTag = rosterSize > 0 and GetLocalPlayerGroupUnitTag()
    if refreshBuffs or rosterSize ~= groupLayout.rosterSize or ownTag ~= groupLayout.ownTag
        or settings.showGroup ~= groupLayout.showGroup then
        groupLayout:ReadMembers(rosterSize, ownTag)
        groupLayout.rosterSize, groupLayout.ownTag, groupLayout.showGroup = rosterSize, ownTag, settings.showGroup
    end
    local members = groupLayout.members
    local size = #members
    for index = size + 1, groupLayout.size do
        local row = groupRows[index]
        row.control:SetHidden(true)
        UpdateBuffs(row.buffs, nil, now, false)
        groupActions.Update(row)
        row.unit, row.account, row.character, row.nearby, row.detailsTooltip = nil, nil, nil, nil, nil
        UpdateGroupHealthAlert(row, false, now, true)
    end
    groupLayout.size = size
    groupLayout:UpdateCompanion(ownTag, now, refreshBuffs)
    groupLayout:UpdateQueueCommand()
    playerLayout.trace.Sample("group-frames", "size", size, "companion-visible", groupLayout.companionVisible == true)
    local visible = mode or size > 0 or groupLayout.companionVisible or groupLayout.waitingForQueue or groupLayout.dungeonReadyCheck
    if not visible then
        groupLayout.noDockRoom = nil
        groupWindow:SetHidden(true)
        return
    end
    local countFormat = mode and "GROUP   %d OF %d" or "GROUP   %d / %d"
    groupHeading:SetText(size < rosterSize and string.format(countFormat, size, rosterSize) or string.format("GROUP   %d", size))
    local removalMode = size > 0 and ownTag and groupActions.RemovalMode()
    local alertThreshold = settings.groupHealthAlertThreshold / 100
    for index = 1, size do
        local row = groupRows[index]
        if not row then
            row = CreateGroupRow(groupWindow)
            groupRows[index] = row
        end
        local member = members[index]
        local tag, unit = member.tag, member.unit
        local character = GetRawUnitName(tag) or ""
        local account = GetUnitDisplayName(tag) or ""
        local changedMember = row.unit ~= unit or row.account ~= account or row.character ~= character
        if changedMember and row.unit then UpdateGroupHealthAlert(row, false, now, true) end
        skillMotion.SetBackdropColors(row.background, member.leader and COLORS.partyLeaderPanel or COLORS.panel,
            member.leader and COLORS.partyLeaderBorder or COLORS.border)
        row.control:SetHidden(false)
        groupLayout.SetRowMode(row, mode)
        local actionMode = removalMode
        if tag == ownTag then actionMode = settings.showGroupManagement and "Leave Group" or nil end
        groupActions.Update(row, tag, actionMode, ownTag, character, account)
        if mode and controlLayout[row.roleName].width ~= 200 then SetLayoutWidth(row.roleName, 200) end
        local isLocal = unit == PLAYER
        local online = isLocal or IsUnitOnline(tag)
        local nearby = online and (isLocal or IsGroupMemberInSameWorldAsPlayer(tag))
        local current, maximum = 0, 0
        if nearby then current, maximum = ReadPower(unit, POWER_HEALTH) end
        local ratio = Ratio(current, maximum)
        local hasHealth = nearby and maximum > 0
        local lowHealth = (not mode or inCombat) and settings.groupHealthAlerts and hasHealth and ratio < alertThreshold
            and (current > 0 or settings.alertDefeatedGroupMembers)
        local name = settings.groupNameFormat == "account" and account ~= "" and account or UnitName(unit)
        if inCombat then
            local characterName = GetUnitName(unit)
            name = zo_strformat(SI_UNIT_NAME, characterName and characterName ~= "" and characterName or character)
        elseif mode then
            name = groupLayout.PlainAccountName(name)
        elseif settings.showGroupLeaderMark and member.leader then
            name = "◆ " .. name
        end
        local level = not mode and settings.showGroupLevels and UnitLevelText(unit)
        SetGroupMemberName(row, name, member.role, level, mode)
        local unitClass = (mode or settings.showGroupClasses) and GetUnitClass(unit)
        local className = unitClass and unitClass ~= "" and zo_strformat("<<C:1>>", unitClass) or ""
        row.className:SetText(className)
        if refreshBuffs or changedMember or row.nearby ~= nearby then
            UpdateBuffs(row.buffs, unit, now, nearby and settings.showGroupBuffs)
        end
        UpdateGroupHealthAlert(row, lowHealth, now)
        if mode then
            row.percent:SetHidden(true)
            local updateDetails = changedMember or refreshBuffs or row.nearby ~= nearby or not row.detailsTooltip
            if (not inCombat or playerLayout.mode.progress < 0.45) and updateDetails then
                groupLayout.UpdatePlayerDetails(row, member, account, online, nearby, className)
            end
            row.name.tooltip = not inCombat and row.detailsTooltip or nil
            if inCombat and hoveredSlot and hoveredSlot.frame == row.name then CloseHoveredTooltip() end
            groupLayout.UpdateCombatMeters(row, hasHealth and unit, current, maximum)
        else
            row.percent:SetHidden(false)
            row.percent:SetText(hasHealth and (settings.groupPercent and PercentText(ratio) or "") or (online and "Away" or "Offline"))
            row.maximum:SetText(settings.groupMax and hasHealth and "Max " .. NumberText(maximum) or "")
            groupLayout.SetHealth(row.health, ratio)
            row.shield.control:SetHidden(not settings.showGroupShield)
            if settings.showGroupShield then SetShield(row.shield, hasHealth and ReadShield(unit) or nil, maximum) end
        end
        row.unit, row.account, row.character, row.nearby = unit, account, character, nearby
    end
    groupLayout:PositionFrames()
end

function playerLayout:SectionPosition(id, y)
    local section = self.sections[id]
    return settings[section.x], y + settings[section.y]
end

function playerLayout:QuickslotsEnabled()
    return self:IsMode() or settings.showQuickslots and (settings.showQuickslotWheel or settings.showActiveQuickslot)
end

function playerLayout:ShowActiveQuickslot()
    return settings.showActiveQuickslot or self:IsMode() and not settings.showQuickslotWheel
end

function playerLayout:InteractionPlacement()
    local placement = settings.interactionPlacement
    if self:IsMode() and placement ~= "off" then return "standalone" end
    return placement
end

function playerLayout:QuickslotsVisible()
    return self:IsMode() or self:QuickslotsEnabled() and self:ShowsForCombat(settings.quickslotsCombatVisibility)
end

function playerLayout:PositionInteractionPanel(width, height, x, top, scale)
    self.interaction.control:SetScale(scale)
    local gap = self.panels:PanelGap() / (scale * playerWindow:GetScale())
    local panelHeight = self.interaction:Layout(width, height, self.widthRatio, activePalette, gap)
    AnchorControl(self.interaction.control, TOP, playerWindow, x, top)
    return panelHeight * scale
end

function playerLayout:PositionStandaloneInteraction()
    local control = self.interaction.control
    local scale = self.panels:Scale("interaction") * self.panels:ModeScale()
    local width = math.min(360, (root:GetWidth() - 20) / (scale * matrix.panelPulseScale))
    control:SetScale(scale)
    self.interaction:Layout(width / self.widthRatio, 82, self.widthRatio, activePalette, self.panels:PanelGap() / scale)
    local position = settings.interactionPosition
    control:ClearAnchors()
    if position then
        control:SetAnchor(TOPLEFT, root, TOPLEFT, position.x, position.y)
    else
        control:SetAnchor(TOP, root, CENTER, settings.interactionOffsetX, settings.interactionOffsetY)
    end
end

function playerLayout:InactiveSkillBar(activeBar, hasBackup)
    if not hasBackup then return end
    if self:IsMode() then
        if self.mode.target == 0 and self.mode.progress == 0 then return end
        if not skillMotion.IsWeaponBar(activeBar) then
            local pair = GetActiveWeaponPairInfo()
            if pair == ACTIVE_WEAPON_PAIR_MAIN then
                activeBar = HOTBAR_CATEGORY_PRIMARY
            elseif pair == ACTIVE_WEAPON_PAIR_BACKUP then
                activeBar = HOTBAR_CATEGORY_BACKUP
            else
                return
            end
        end
    elseif not settings.bothSkills or not skillMotion.IsWeaponBar(activeBar) then
        return
    end
    return activeBar == HOTBAR_CATEGORY_PRIMARY and HOTBAR_CATEGORY_BACKUP or HOTBAR_CATEGORY_PRIMARY
end

function playerLayout:SkillPanelMetrics(measureOnly)
    local isMatrix = activePalette == THEMES.matrix
    local paddingX = isMatrix and matrix.skillPaddingX or SKILL_PANEL_PADDING
    local paddingY = isMatrix and matrix.skillPaddingY or SKILL_PANEL_PADDING
    local activeY, width = paddingY, skillBars.active.width
    if self.showBackupSkillRow then
        -- Expand the frame before fading in the smaller row so the tiles have room.
        local mode = self:IsMode()
        local expansion = mode and math.min(1, self.mode.progress / 0.75) or 1
        local gap = mode and self.panels:PanelGap() or 5
        activeY = activeY + (skillBars.back.height + gap) * expansion
        width = math.max(width, skillBars.back.width)
    end
    width = width + 2 * paddingX
    local height = activeY + skillBars.active.height + paddingY
    if not measureOnly then
        if controlLayout[skillPanel].width ~= width then SetLayoutWidth(skillPanel, width) end
        skillPanel:SetHeight(height)
    end
    return width, height, activeY, paddingY, paddingX
end

function playerLayout:PlaceSkillPanel(x, top, scale, activeY, paddingY, contentWidth)
    for _, row in ipairs({skillBars.active, skillBars.back}) do
        if row.frameContentWidth ~= contentWidth then
            row.frameContentWidth = contentWidth
            if row.keyHeight then skillMotion.PositionTiles(row) end
        end
    end
    skillPanel:SetScale(scale)
    skillBars.active.control:SetScale(scale)
    skillBars.back.control:SetScale(scale)
    AnchorControl(skillPanel, TOP, playerWindow, x, top)
    AnchorControl(skillBars.active.control, TOP, playerWindow, x, top + activeY * scale)
    if self.showBackupSkillRow then
        local backup = skillBars.back.control
        local opacity = self:IsMode() and alertResize.Ease(Clamp((self.mode.progress - 0.75) / 0.25, 0, 1)) or 1
        backup:SetAlpha(opacity)
        backup:SetHidden(opacity == 0 or skillPanel:IsHidden())
        AnchorControl(backup, TOP, playerWindow, x, top + paddingY * scale)
    end
end

function playerLayout:QuickslotMetrics()
    local isMatrix = activePalette == THEMES.matrix
    local paddingX = isMatrix and matrix.skillPaddingX or SKILL_PANEL_PADDING
    local paddingY = isMatrix and 9 or 5
    local width = controlLayout[quickslots.control].width + 2 * paddingX
    if settings.showQuickslotWheel and self:ShowActiveQuickslot() then
        width = math.max(width, SkillRowWidth(ACTIVE_SLOT_SIZE) + 2 * paddingX)
    end
    local gutter = self.panels:IsLocked() and 0 or quickslots.moveGutter
    width = width + gutter
    local height = quickslots.height + 2 * paddingY
    if controlLayout[quickslots.background].width ~= width then SetLayoutWidth(quickslots.background, width) end
    quickslots.background:SetHeight(height)
    return width, height, paddingY, gutter
end

function playerLayout:PlaceQuickslots(x, top, scale, paddingY, gutter, frameScale, frameHeight)
    quickslots.background:SetScale(frameScale or scale)
    if frameHeight then quickslots.background:SetHeight(frameHeight / frameScale) end
    quickslots.control:SetScale(scale)
    AnchorControl(quickslots.background, TOP, playerWindow, x, top)
    AnchorControl(quickslots.control, TOP, playerWindow, x + gutter * scale / 2, top + paddingY * scale)
end

function playerLayout:AnchorPlayerWindow(bottomOffset)
    if self.playerBottomAnchor == bottomOffset then return end
    self.playerBottomAnchor = bottomOffset
    AnchorControl(playerWindow, BOTTOM, root, 0, bottomOffset)
end

function playerLayout:GamePanelWidth(key, combatKey, defaultWidth, viewportScale)
    local editor, mode = self.editor, self.mode
    local viewportWidth = defaultWidth * viewportScale
    local exploration = editor:ProfileDimension(false, key, true, viewportWidth)
    local combat = editor:ProfileDimension(true, combatKey or key, true, viewportWidth)
    return mode.Mix(exploration, combat, mode.progress) / viewportScale
end

function playerLayout:PositionModePanels()
    local progress, mix = self.mode.progress, self.mode.Mix
    local baseScale = settings.scale * settings.playerHeight / 10000 * self.panels:ModeScale()
    local insetX, insetY = self.HudEdgeInset()
    local widthToViewport = baseScale * self.widthRatio
    local gapX, gapY = insetX / widthToViewport, insetY / baseScale

    -- Match the compact exploration guide and the taller red combat guide.
    local centerWidth = (root:GetWidth() - 2 * (self:SideColumnWidth() + 2 * insetX)) / (baseScale * self.widthRatio)
    local widthLimit = math.min(centerWidth, root:GetWidth() * mix(0.366, 0.367, progress) / (baseScale * self.widthRatio))
    local heightLimit = (root:GetHeight() * mix(0.105, 0.275, progress) - insetY) / baseScale
    if widthLimit <= gapX or heightLimit <= 3 * gapY then return end
    local skillWidth, skillHeight, activeY, skillPadding, skillPaddingX = self:SkillPanelMetrics(true)
    local paddingX, paddingY = self:AttributePadding()
    local explorationHeight = (skillBars.active.height + 2 * skillPadding) * self.attributeHeightScale
    local attributeWidth = mix(skillWidth, ResourceLayoutWidth(HealthSectionWidth()) + 2 * paddingX, progress)
    -- Separate the two rows before Stamina and XP move across each other.
    local rowProgress = alertResize.Ease(Clamp(progress / 0.5, 0, 1))
    local columnProgress = alertResize.Ease(Clamp((progress - 0.5) / 0.35, 0, 1))
    local attributeHeight = mix(explorationHeight, resources.alertHeight + 2 * paddingY, rowProgress)

    -- Lift Attributes clear of Abilities before moving both frames to the center.
    local stack = alertResize.Ease(Clamp(progress / 0.6, 0, 1))
    local center = alertResize.Ease(Clamp((progress - 0.6) / 0.4, 0, 1))
    local skillPreferred = self.panels:Scale("abilities") * mix(0.94, 0.94 * 1.22, progress)
    local attributePreferred = mix(skillPreferred, self.panels:Scale("attributes") * 1.24, progress)
    local explorationWidth = math.min(skillWidth * skillPreferred, (widthLimit - gapX) / 2)
    local referenceFrameWidth = math.min(mix(explorationWidth, widthLimit, center),
        (widthLimit - (1 - center) * gapX) / (2 - center))
    local maximumWidth = (centerWidth - (1 - center) * gapX) / (2 - center)
    local minimumWidth = math.min(maximumWidth, 96 / widthToViewport)
    local skillDefault = referenceFrameWidth * self:GamePanelValue("geurtsyAbilityAttributeWidthPercent", "abilityWidth") / 100
    local attributeDefault = referenceFrameWidth * self:GamePanelValue("geurtsyAbilityAttributeWidthPercent", "attributeWidth") / 100
    local skillFrameWidth = Clamp(self:GamePanelWidth("explorationRowWidth", "abilityRowWidth", skillDefault, widthToViewport),
        minimumWidth, maximumWidth)
    local attributeFrameWidth = Clamp(self:GamePanelWidth("explorationRowWidth", "attributeRowWidth", attributeDefault, widthToViewport),
        minimumWidth, maximumWidth)

    local quickWidth, quickHeight, quickPadding, gutter = self:QuickslotMetrics()
    local preferredQuickScale = math.min(self.panels:Scale("quickslots"), 0.85 * referenceFrameWidth / quickWidth)
    local nameHeight = settings.showPlayerName and PLAYER_NAME_HEIGHT or 0
    local buffWidth = controlLayout[playerBuffs.control].width
    if nameHeight > 0 then buffWidth = math.max(buffWidth, controlLayout[playerName].width) end
    local buffStripHeight = playerBuffs.height > 0 and playerBuffs.height or (self.editor.active and playerBuffs.size or 0)
    local buffContentHeight = nameHeight + buffStripHeight
    local gaps = (1 + stack + (buffContentHeight > 0 and 1 or 0)) * gapY
    local buffScale = math.min(self.panels:Scale("buffs"), widthLimit / buffWidth)
    if buffContentHeight > 0 then
        buffScale = math.min(buffScale, (heightLimit - gaps) / (2 * buffContentHeight))
    end
    local available = heightLimit - gaps - buffContentHeight * buffScale
    local rows = 1 + stack
    -- Quick Slots can use up to 60% of a main row's height. Use the bound for the
    -- case that runs out of room first, whether that is its width or its height.
    local maximumFrameHeight = math.max((available - quickHeight * preferredQuickScale) / rows, available / (rows + 0.6))
    local preferredFrameHeight = math.max(skillHeight * skillPreferred, attributeHeight * attributePreferred)
    local referenceFrameHeight = mix(math.min(preferredFrameHeight, maximumFrameHeight), maximumFrameHeight, progress)
    local referenceQuickScale = math.min(preferredQuickScale, 0.6 * referenceFrameHeight / quickHeight)
    local skillHeightScale = self:GamePanelValue("geurtsyAbilityAttributeHeightPercent", "abilityHeight") / 100
    local attributeHeightScale = self:GamePanelValue("geurtsyAbilityAttributeHeightPercent", "attributeHeight") / 100
    local skillFrameHeight, attributeFrameHeight = referenceFrameHeight * skillHeightScale,
        referenceFrameHeight * attributeHeightScale
    local smallerHeight = math.min(skillFrameHeight, attributeFrameHeight)
    local editor = self.editor
    local quickDefaultWidth = quickWidth * referenceQuickScale * self:GamePanelValue("geurtsyQuickslotWidthPercent") / 100
    local heightDefault = math.min(quickHeight * referenceQuickScale * self:GamePanelValue("geurtsyQuickslotHeightPercent") / 100,
        smallerHeight - math.min(gapY, smallerHeight / 2))
    local quickFrameWidth = Clamp(self:GamePanelWidth("quickslotWidth", nil, quickDefaultWidth, widthToViewport),
        math.min(centerWidth, 96 / widthToViewport), centerWidth)
    local height = mix(editor:ProfileDimension(false, "quickslotHeight", false, heightDefault * baseScale),
        editor:ProfileDimension(true, "quickslotHeight", false, heightDefault * baseScale), progress) / baseScale
    local maximumQuickHeight = math.max(heightDefault, math.min(root:GetHeight() * 0.12 / baseScale, smallerHeight * 1.5))
    local quickFrameScale = quickFrameWidth / quickWidth
    local quickFrameHeight = Clamp(height, math.min(maximumQuickHeight, 20 / baseScale), maximumQuickHeight)
    local quickScale = math.min(quickFrameScale, quickFrameHeight / quickHeight)
    local quickInset = (quickFrameHeight / quickScale - quickHeight) / 2
    local skillScale = math.min(skillPreferred * skillHeightScale, skillFrameWidth / skillWidth, skillFrameHeight / skillHeight)
    local attributeScale = math.min(attributePreferred * attributeHeightScale, attributeFrameWidth / attributeWidth,
        attributeFrameHeight / attributeHeight)

    local nameScale = buffScale
    local nameFrameHeight = nameHeight * nameScale
    local visibleBuffWidth = playerBuffs.visibleWidth or buffWidth
    local buffWidthLimit = math.min(centerWidth, widthLimit * math.max(1, self:GamePanelValue("geurtsyBuffWidthPercent") / 100))
    buffScale = math.min(buffScale * self:GamePanelValue("geurtsyBuffHeightPercent") / 100 * (playerBuffs.widthFit or 1),
        buffWidthLimit / visibleBuffWidth)
    local buffFrameWidth = Clamp(self:GamePanelWidth("buffWidth", nil, visibleBuffWidth * buffScale, widthToViewport),
        math.min(centerWidth, 42 / widthToViewport), centerWidth)
    buffScale = math.min(buffScale, buffFrameWidth / visibleBuffWidth)
    local buffHeight = buffStripHeight * buffScale + nameFrameHeight

    local attributesBottom = (skillFrameHeight + gapY) * stack
    local quickBottom = math.max(skillFrameHeight, attributesBottom + attributeFrameHeight) + gapY
    local quickTop = quickBottom + quickFrameHeight
    local totalHeight = quickTop + (buffHeight > 0 and gapY + buffHeight or 0)
    local frameX = ((skillFrameWidth + attributeFrameWidth) / 2 + gapX) * (1 - center) / 2
    local dockWidth = math.max(skillFrameWidth, attributeFrameWidth) + 2 * frameX

    self:AnchorPlayerWindow(-insetY)
    if playerWindow:GetScale() ~= baseScale then playerWindow:SetScale(baseScale) end
    local accessoryWidth = math.max(buffWidth * nameScale, buffFrameWidth, quickFrameWidth)
    playerWindow:SetWidth(math.max(dockWidth, accessoryWidth) * self.widthRatio)
    playerWindow:SetHeight(totalHeight)

    local skillLocalWidth = skillFrameWidth / skillScale
    if controlLayout[skillPanel].width ~= skillLocalWidth then SetLayoutWidth(skillPanel, skillLocalWidth) end
    skillPanel:SetHeight(skillFrameHeight / skillScale)
    local skillInset = (skillFrameHeight / skillScale - skillHeight) / 2
    self:PlaceSkillPanel(-frameX, totalHeight - skillFrameHeight, skillScale, activeY + skillInset,
        skillPadding + skillInset, skillLocalWidth - 2 * skillPaddingX)

    attributeFrameWidth = attributeFrameWidth / attributeScale
    local attributeTop = totalHeight - attributesBottom - attributeFrameHeight
    attributeFrameHeight = attributeFrameHeight / attributeScale
    ResizeAttributeLayout(resources, attributeFrameWidth - 2 * paddingX, rowProgress, columnProgress, explorationHeight)
    if controlLayout[resources.control].width ~= attributeFrameWidth then SetLayoutWidth(resources.control, attributeFrameWidth) end
    if controlLayout[resources.background].width ~= attributeFrameWidth then SetLayoutWidth(resources.background, attributeFrameWidth) end
    resources.control:SetHeight(attributeFrameHeight)
    resources.background:SetHeight(attributeFrameHeight)
    resources.card:SetHeight(attributeHeight - 2 * paddingY)
    resources.control:SetScale(attributeScale)
    AnchorControl(resources.control, TOP, playerWindow, frameX, attributeTop)
    AnchorControl(resources.background, TOP, resources.control, 0, 0)
    AnchorControl(resources.card, TOP, resources.control, 0, paddingY + (attributeFrameHeight - attributeHeight) / 2)

    local restoredAlpha = alertResize.Ease(Clamp((progress - 0.85) / 0.15, 0, 1))
    for _, resource in ipairs({resources.primary[1], resources.primary[2], resources.shield}) do
        resource.control:SetAlpha(restoredAlpha)
        resource.control:SetHidden(restoredAlpha == 0)
    end

    self:PlaceQuickslots(0, totalHeight - quickTop, quickScale, quickPadding + quickInset, gutter,
        quickFrameScale, quickFrameHeight)
    playerName:SetScale(nameScale)
    playerBuffs.control:SetScale(buffScale)
    AnchorControl(playerName, TOP, playerWindow, 0, 0)
    AnchorControl(playerBuffs.control, TOP, playerWindow, 0, nameFrameHeight)
    local buffRow = playerBuffs.visible and playerBuffs.rowLayout
    if buffRow then
        local expandedWidth = buffFrameWidth > visibleBuffWidth * buffScale + 0.1 and buffFrameWidth / buffScale or nil
        if expandedWidth ~= buffRow.expandedWidth then
            local intervals = math.min(buffRow.shown, buffRow.columns) - 1
            local step = expandedWidth and intervals > 0 and (expandedWidth - playerBuffs.size) / intervals or buffRow.naturalStep
            self:PositionBuffSlots(playerBuffs, buffRow.shown, buffRow.columns, buffRow.alignment,
                buffRow.step, step, expandedWidth or buffRow.naturalWidth)
            buffRow.expandedWidth = expandedWidth
        end
    end
    local buffBounds = self.editor.buffBounds
    if buffBounds then
        local showBounds = self.editor.active and not self:PanelHidden("buffs")
        buffBounds:SetHidden(not showBounds)
        if showBounds then
            buffBounds:SetDimensions(buffFrameWidth * self.widthRatio, buffStripHeight * buffScale)
            AnchorControl(buffBounds, TOP, playerWindow, 0, nameFrameHeight)
            self.editor.buffTitle:SetHidden(playerBuffs.height > 0)
        end
    end
    if self.interaction.active then self:PositionStandaloneInteraction() end
end

function playerLayout:PositionAttributes(y, gap, paddingX, paddingY)
    if not settings.showAttributes then return y end
    local x, top = self:SectionPosition("attributes", y)
    local scale = resources.alertScale
    local attributeScale = self.panels:Scale("attributes")
    resources.control:SetScale(attributeScale)
    AnchorControl(resources.control, TOP, playerWindow, x, top + paddingY * scale * attributeScale)
    local height = (resources.alertHeight + 2 * paddingY) * scale
    if self.interaction.active and settings.interactionPlacement == "attributes" then
        local width = (controlLayout[resources.control].width + 2 * paddingX) * scale
        height = self:PositionInteractionPanel(width, height, x, top, attributeScale)
    else
        height = height * attributeScale
    end
    return y + height + gap
end

function playerLayout:PositionQuickslots(y, gap)
    if not self:QuickslotsVisible() then return y end
    local x, top = self:SectionPosition("quickslots", y)
    local _, height, paddingY, gutter = self:QuickslotMetrics()
    local scale = self.panels:Scale("quickslots")
    self:PlaceQuickslots(x, top, scale, paddingY, gutter)
    return y + height * scale + gap
end

function playerLayout:PositionPanels()
    if self:IsMode() then
        self:PositionModePanels()
        return
    end
    local scale = resources.alertScale
    local resourceWidth = controlLayout[resources.control].width
    local resourcePaddingX, resourcePaddingY = self:AttributePadding()
    local windowWidth = math.max(resourceWidth + 2 * PLAYER_INSET, (resourceWidth + 2 * resourcePaddingX) * scale + 6)
    playerWindow:SetWidth(windowWidth * self.widthRatio)

    -- Size the default stack from its content, then offset each section independently.
    local y, gap = 0, self.panels:PanelGap() / playerWindow:GetScale()
    local buffScale = self.panels:Scale("buffs")
    playerName:SetScale(buffScale)
    playerBuffs.control:SetScale(buffScale)
    local nameHeight = settings.showPlayerName and PLAYER_NAME_HEIGHT or 0
    local buffHeight = self:BuffsVisible() and playerBuffs.height or 0
    local buffSectionHeight = nameHeight + buffHeight
    local buffX, buffTop = self:SectionPosition("buffs", y)
    AnchorControl(playerName, TOP, playerWindow, buffX, buffTop)
    if buffSectionHeight > 0 then
        AnchorControl(playerBuffs.control, TOP, playerWindow, buffX, buffTop + nameHeight * buffScale)
        y = y + buffSectionHeight * buffScale + gap
    end

    if settings.playerSectionOrder == "attributesFirst" then
        y = self:PositionAttributes(y, gap, resourcePaddingX, resourcePaddingY)
        y = self:PositionQuickslots(y, gap)
    else
        y = self:PositionQuickslots(y, gap)
        y = self:PositionAttributes(y, gap, resourcePaddingX, resourcePaddingY)
    end

    if self:AbilitiesVisible() then
        local x, top = self:SectionPosition("abilities", y)
        local width, height, activeY, paddingY = self:SkillPanelMetrics()
        local skillScale = self.panels:Scale("abilities")
        self:PlaceSkillPanel(x, top, skillScale, activeY, paddingY)
        if self.interaction.active and settings.interactionPlacement == "abilities" then
            height = self:PositionInteractionPanel(width, height, x, top, skillScale)
        else
            height = height * skillScale
        end
        y = y + height + gap
    end

    playerWindow:SetHeight(math.max(0, y - gap) + 7)
    if self.interaction.active and settings.interactionPlacement == "standalone" then
        self:PositionStandaloneInteraction()
    end
end

local function UpdatePlayer(now, refreshDetails)
    local mode = playerLayout:IsMode()
    local nameVisible = settings.showPlayerName and not playerLayout:PanelHidden("buffs")
    local attributesVisible = (mode or settings.showAttributes) and not playerLayout:PanelHidden("attributes")
    local skillsVisible = playerLayout:AbilitiesVisible() and not playerLayout:PanelHidden("abilities")
    local placement = playerLayout:InteractionPlacement()
    local standalone = placement == "standalone"
    local interactionTargetVisible = standalone or (placement == "attributes" and attributesVisible)
        or (placement == "abilities" and skillsVisible)
    local interaction = playerLayout.interaction
    local interactionParent = standalone and root or playerWindow
    if interaction.control:GetParent() ~= interactionParent then
        interaction.control:ClearAnchors()
        interaction.control:SetParent(interactionParent)
        interaction.control:SetClampedToScreen(standalone)
    end
    local showingInteraction = interaction:UpdateHud(interactionTargetVisible)
    local hideAbilities = not skillsVisible or (showingInteraction and placement == "abilities")
    local buffsVisible = playerLayout:BuffsVisible() and not playerLayout:PanelHidden("buffs")
    local quickslotsVisible = playerLayout:QuickslotsVisible() and not playerLayout:PanelHidden("quickslots")
    playerWindow:SetHidden(not (nameVisible or attributesVisible or skillsVisible or buffsVisible or quickslotsVisible
        or mode and playerLayout.editor.active and not playerLayout:PanelHidden("buffs")))
    playerName:SetHidden(not nameVisible)
    if nameVisible then playerName:SetText(UnitName(PLAYER)) end
    local level = GetUnitLevel(PLAYER)
    resources.control:SetHidden(not attributesVisible or (showingInteraction and placement == "attributes"))
    local attributesHeight, healthRatio, magickaRatio, staminaRatio = 0, nil, nil, nil
    if attributesVisible then
        attributesHeight, healthRatio, magickaRatio, staminaRatio = UpdateAttributes(resources, level, now)
    else
        alertResize.ResetResources()
        healthRatio = settings.playerHealthAlerts and playerLayout.ReadWarningRatio(POWER_HEALTH)
        magickaRatio = settings.playerMagickaAlerts and playerLayout.ReadWarningRatio(POWER_MAGICKA)
        staminaRatio = settings.playerStaminaAlerts and playerLayout.ReadWarningRatio(POWER_STAMINA)
    end
    local lowHealth, lowMagicka, lowStamina = playerLayout:LowResources(healthRatio, magickaRatio, staminaRatio)
    playerLayout.resourceWarning:Update(now, lowHealth and healthRatio, lowMagicka and magickaRatio,
        lowStamina and staminaRatio, mode and resources.showingMount, settings.warnMissingFood and indicatorLayout.foodMissing)
    local alertPower = not mode and attributesVisible and SelectPlayerAlert(lowHealth, lowMagicka, lowStamina) or nil
    UpdatePlayerAttributeAlert(resources, alertPower, now, attributesHeight, not attributesVisible)
    if refreshDetails then
        UpdateBuffs(playerBuffs, PLAYER, now, buffsVisible, true)
    end

    local hasBackup = level >= GetWeaponSwapUnlockedLevel()
    local activeBar = GetActiveHotbarCategory()
    local shownBackup = skillsVisible and playerLayout:InactiveSkillBar(activeBar, hasBackup)
    playerLayout.showBackupSkillRow = not not shownBackup
    local shownBar = skillsVisible and activeBar
    local actionRow = skillBars.active
    local keyHeight = skillsVisible and settings.showSkillHotkeys and SKILL_KEY_HEIGHT or 0
    quickslots.control:SetHidden(not quickslotsVisible)
    quickslots.background:SetHidden(not quickslotsVisible)
    quickslots.moveHandle:SetHidden(playerLayout.panels:IsLocked())
    if quickslotsVisible then
        UpdateQuickslots(refreshDetails)
    else
        hud.quickslotPicker:Close()
    end
    skillPanel:SetHidden(hideAbilities)
    if shownBackup then
        UpdateSkillRow(skillBars.back, shownBackup, activeBar, settings.showBackBarHotkeys and keyHeight or 0, now)
    else
        skillBars.back.animating = false
        skillBars.back.control:SetHidden(true)
    end
    if skillsVisible then
        if skillMotion.panelWeaponCategory ~= activeBar then
            skillMotion.SetWeaponBackdrop(skillPanel, nil, skillMotion.panelWeaponCategory, activeBar, COLORS.border, now)
            skillMotion.panelWeaponCategory = activeBar
        end
        UpdateSkillRow(actionRow, activeBar, activeBar, keyHeight, now)
    else
        ClearSkillPresses()
        if not settings.showSkillExpiryAlerts and next(skillMotion.states) then skillMotion.Reset() end
    end
    actionRow.control:SetHidden(hideAbilities)
    if settings.showSkillExpiryAlerts then
        if shownBar ~= HOTBAR_CATEGORY_PRIMARY and shownBackup ~= HOTBAR_CATEGORY_PRIMARY then
            skillMotion.TrackHiddenBar(HOTBAR_CATEGORY_PRIMARY, now, activeBar)
        end
        if hasBackup and shownBar ~= HOTBAR_CATEGORY_BACKUP and shownBackup ~= HOTBAR_CATEGORY_BACKUP then
            skillMotion.TrackHiddenBar(HOTBAR_CATEGORY_BACKUP, now, activeBar)
        end
    end
    playerLayout:PositionPanels()
end

function alertResize.HasPending()
    if resources.alertScaleStarted or skillBars.active.animating or skillBars.back.animating or next(skillMotion.weaponFades) then
        return true
    end
    for _, resource in ipairs(resources.primary) do
        if resource.tweenStarted or resource.damageFlashStarted then return true end
    end
    return false
end

function alertResize.Stop()
    if not alertResize.running then return end
    EVENT_MANAGER:UnregisterForUpdate(alertResize.updateName)
    alertResize.running = false
end

function alertResize.Advance()
    local now = GetFrameTimeSeconds()
    skillMotion.AdvanceWeaponFades(now)
    alertResize.AdvanceResources(now)
    local playerResized = resources.alertScaleStarted ~= nil
    if playerResized then
        UpdatePlayerAttributeAlert(resources, resources.alertPower, now, resources.alertHeight)
    end
    if skillBars.active.animating and skillMotion.AdvanceRow(skillBars.active, now) then playerResized = true end
    if skillBars.back.animating and skillMotion.AdvanceRow(skillBars.back, now) then playerResized = true end
    if playerResized then
        playerLayout:PositionPanels()
        local panels = playerLayout.panels
        panels:Arrange(panels.drag and panels.drag.target)
    end
    if not alertResize.HasPending() then alertResize.Stop() end
end

function alertResize.Start()
    if alertResize.running or not alertResize.HasPending() then return end
    alertResize.running = true
    EVENT_MANAGER:RegisterForUpdate(alertResize.updateName, 0, alertResize.Advance)
end

function alertResize.OnPowerUpdate(_, _, _, power, current, maximum, effective)
    if not ticking or not (settings.showAttributes or playerLayout:IsMode()) then return end
    if power == POWER_MOUNT and resources.showingMount then power = POWER_STAMINA
    elseif power == POWER_STAMINA and resources.showingMount then return end
    for _, resource in ipairs(resources.primary) do
        if power == resource.power then
            local limit = effective > 0 and effective or maximum
            alertResize.SetResourceTarget(resource, current, limit, Ratio(current, limit), GetFrameTimeSeconds())
            alertResize.Start()
            return
        end
    end
end

function nativePanels.AddTarget(targets, target)
    if target then targets[target] = true end
end

function nativePanels:Update()
    local controls, unitFrames = {}, {}
    local add = self.AddTarget
    if ticking and settings.enabled then
        local mode = playerLayout:IsMode()
        if mode or settings.hideDefaultAttributes and settings.showAttributes then
            add(controls, ZO_PlayerAttributeHealth)
            add(controls, ZO_PlayerAttributeMagicka)
            add(controls, ZO_PlayerAttributeStamina)
            if mode or settings.showMountStamina then add(controls, ZO_PlayerAttributeMountStamina) end
        end
        if (mode or settings.hideDefaultBuffs) and playerLayout:BuffsVisible() then
            add(controls, ZO_BuffDebuffTopLevelSelfContainer)
        end

        if ZO_ActionBar_GetButton and (mode or settings.hideDefaultSkills or settings.hideDefaultQuickslot) then
            local activeBar = GetActiveHotbarCategory()
            if (mode or settings.hideDefaultSkills) and playerLayout:AbilitiesVisible() and skillMotion.IsWeaponBar(activeBar) then
                local backupBar = activeBar == HOTBAR_CATEGORY_PRIMARY and HOTBAR_CATEGORY_BACKUP or HOTBAR_CATEGORY_PRIMARY
                for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
                    local active = ZO_ActionBar_GetButton(slot, activeBar)
                    local backup = ZO_ActionBar_GetButton(slot, backupBar)
                    add(controls, active and active.slot)
                    add(controls, backup and backup.slot)
                end
                add(controls, ZO_ActionBar1KeybindBG)
            end
            if (mode or settings.hideDefaultQuickslot) and playerLayout:QuickslotsEnabled() then
                local quickslot = ZO_ActionBar_GetButton(GetCurrentQuickslot(), QUICKSLOT_CATEGORY)
                add(controls, quickslot and quickslot.slot)
            end
        end

        if ZO_UnitFrames_GetUnitFrame then
            if settings.hideDefaultTargetFrame and indicatorLayout.target.hasLiveTarget then
                add(unitFrames, ZO_UnitFrames_GetUnitFrame(indicatorLayout.target.unitTag))
            end
            if (mode or settings.hideDefaultGroup) and settings.showGroup and not groupLayout.noDockRoom then
                for index = 1, GetGroupSize() do
                    local tag = GetGroupUnitTagByIndex(index)
                    if tag then add(unitFrames, ZO_UnitFrames_GetUnitFrame(tag)) end
                end
            end
            if settings.hideDefaultCompanion and groupLayout.companionVisible and not groupLayout.noDockRoom then
                add(unitFrames, ZO_UnitFrames_GetUnitFrame("companion"))
                local ownTag = GetLocalPlayerGroupUnitTag()
                local companionTag = ownTag and ownTag ~= "" and GetCompanionUnitTagByGroupUnitTag(ownTag)
                if companionTag then add(unitFrames, ZO_UnitFrames_GetUnitFrame(companionTag)) end
            end
        end
    end

    -- Let ESO manage the normal visibility of these controls when their replacements are off.
    for control, wasHidden in pairs(self.controls) do
        if not controls[control] then
            control:SetHandler("OnShow", nil, ADDON)
            self.controls[control] = nil
            control:SetHidden(wasHidden)
        end
    end
    for control in pairs(controls) do
        if self.controls[control] == nil then
            self.controls[control] = control:IsHidden()
            control:SetHandler("OnShow", function(shown)
                self.controls[shown] = false
                shown:SetHidden(true)
            end, ADDON)
            control:SetHidden(true)
        end
    end

    for frame in pairs(self.unitFrames) do
        if not unitFrames[frame] then frame:SetHiddenForReason(ADDON, false) end
    end
    for frame in pairs(unitFrames) do
        if not self.unitFrames[frame] then frame:SetHiddenForReason(ADDON, true) end
    end
    self.unitFrames = unitFrames
end

local function Refresh()
    if not activeCharacter or not IsPlayerActivated() or SCENE_MANAGER.isLoadingScreenShown then return end
    local now = GetFrameTimeSeconds()
    local refreshDetails = now >= nextDetailRefresh
    local foodName, foodTime
    if refreshDetails then
        nextDetailRefresh = now + 0.30
        matrix.UpdateChatFrame()
        matrix.UpdateCombatChat()
        if settings.warnMissingFood or settings.showUpkeepFood and playerLayout:UpkeepVisible() then
            foodName, foodTime = ReadFoodStatus()
        end
        indicatorLayout.foodMissing = settings.warnMissingFood and not foodName
    end
    UpdatePlayer(now, refreshDetails)
    UpdateGroup(now, refreshDetails)
    indicatorLayout.target:Refresh(now, refreshDetails)
    playerLayout.panels:Arrange(playerLayout.panels.drag and playerLayout.panels.drag.target)
    nativePanels:Update()
    if refreshDetails then
        playerLayout.trace.Sample("panels-update", "player", not playerWindow:IsHidden(), "group", not groupWindow:IsHidden(),
            "skills", settings.showSkills, "quickslots", settings.showQuickslots, "indicators", settings.showIndicators)
        UpdateIndicators(foodName, foodTime)
        if playerLayout:IsMode() then
            matrix.AnchorCompass()
            AnchorIndicators()
            playerLayout:LayoutMinimapStack()
        end
        RefreshHoveredTooltip(now)
        playerLayout.editor:UpdateHandles()
    end
    alertResize.Start()
end

local function ResizeWindow(window, layout, baseWidth, scale, width, height)
    window:SetScale(scale * height / 100)
    -- ESO's uniform scale sets the height. The aspect ratio compensates in the horizontal layout.
    local widthRatio = width / height
    if layout.widthRatio ~= widthRatio or layout.baseWidth ~= baseWidth then
        window:SetWidth(baseWidth * widthRatio)
        layout.baseWidth = baseWidth
    end
    if layout.widthRatio ~= widthRatio then
        layout.widthRatio = widthRatio
        for control, bounds in pairs(layout.controls) do ResizeControlWidth(control, bounds) end
    end
end

function playerLayout:ExpandRightPanel(panel)
    if not self:IsMode() then return end
    settings.geurtsyExpandedRightPanel = panel
    self.editor.saved.sizes.lootHeight = nil
    self.editor:Save()
    self:LayoutMinimapStack()
end

function playerLayout:LayoutMinimapStack()
    local minimap = _G.GeurtsESOBeastMinimapWindow
    local lootLog = self.lootLog
    if not self:IsMode() then
        if minimap and minimap.SetGeurtsyDock then minimap:SetGeurtsyDock() end
        lootLog:DockTo()
        hud.questTracker:DockTo()
        return
    end
    local insetX, insetY = self.HudEdgeInset()
    local width = self:SideColumnWidth()
    local editor = self.editor
    local available = root:GetHeight() - (minimap and 4 or 3) * insetY
    if available <= 0 then return end
    local expanded = settings.geurtsyExpandedRightPanel
    local logHeight, journalHeight, mapHeight
    if minimap then
        editor.mapDefault = editor.mapDefault or math.max(90, minimap:GetBottom() - minimap:GetTop())
        logHeight, journalHeight, mapHeight = editor:RightHeights(available, editor.mapDefault, expanded)
        if minimap.SetGeurtsyDock then
            minimap:SetGeurtsyDock(width, mapHeight, insetX, insetY)
        else
            self:AnchorPanelAt(minimap, GuiRoot, {point = BOTTOMRIGHT, x = -insetX, y = -insetY})
        end
    else
        local minimum = math.min(90, available / 2)
        local defaultLogHeight = available * (expanded == "journal" and 0.25 or 0.75)
        logHeight = Clamp(editor:Get("lootHeight", false, defaultLogHeight), minimum, available - minimum)
        journalHeight = available - logHeight
    end
    lootLog:DockTo(root, width, logHeight, expanded ~= "journal", -insetX, insetY)
    hud.questTracker:DockTo(lootLog.panel, width, journalHeight, expanded == "journal", insetY)
    self:SizePerformanceMonitor()
end

local function ApplySettings()
    playerLayout.trace.Event("apply-settings", "enabled", settings.enabled, "scale", settings.scale, "opacity", settings.opacity)
    hud.deathRecap:Configure(settings)
    ApplyTheme()
    if not playerLayout:QuickslotsVisible() then hud.quickslotPicker:Close() end
    hud.quickslotPicker:ApplySettings()
    if not settings.showSkillExpiryAlerts then skillMotion.StopFloats() end
    skillMotion.PositionFloatLane()
    resources.background:SetHidden(not resources.alertStarted and activePalette == THEMES.woodland)
    local scale = settings.scale / 100 * playerLayout.panels:ModeScale()
    local opacity = settings.opacity / 100
    skillMotion.floats.lane:SetScale(scale * settings.skillExpiryAlertSize / 100)
    local playerWidth = ResizeAttributeLayout(resources) + 2 * PLAYER_INSET
    if controlLayout[playerName].width ~= playerWidth then SetLayoutWidth(playerName, playerWidth) end
    ResizeWindow(playerWindow, playerLayout, playerWidth, scale, settings.playerWidth, settings.playerHeight)
    playerWindow:SetAlpha(opacity)
    for _, row in pairs(skillBars) do
        for _, slot in ipairs(row.slots) do
            ApplySkillDurationBarAppearance(slot.durationBar)
        end
    end
    if skillPreview then ApplySkillDurationBarAppearance(skillPreview.slot.durationBar) end
    if not playerLayout:IsMode() then playerLayout:AnchorPlayerWindow(-settings.playerBottom) end
    ResizeWindow(groupWindow, groupLayout, GROUP_WIDTH, scale * playerLayout.panels:Scale("group"), settings.groupWidth, settings.groupHeight)
    groupWindow:SetAlpha(opacity)
    cursorHotkey.control:SetAlpha(opacity)
    cursorHotkey.RefreshBinding()
    indicatorLayout.target.control:SetAlpha(opacity)
    matrix.PositionIndicators()
    AnchorIndicators()
    playerLayout:ApplyPerformanceMonitorExpansion()
    if not playerLayout:IsMode() then playerLayout:PositionPerformanceMonitor() end
    groupLayout:AnchorWindow()
    matrix.UpdateCompass(true)
    matrix.UpdateChatFrame()
    playerLayout:LayoutMinimapStack()
    hud.questTracker:Refresh()
    playerLayout.lootLog:ApplyAppearance()
    cursorHotkey:Anchor()
    nextDetailRefresh = 0
    if ticking then Refresh() end
    playerLayout:ApplyModeVisibility()
end

function playerLayout:FadeModeCompass()
    local mode, frame = self.mode, ZO_CompassFrame
    if not frame then return end
    local progress = ticking and self:IsMode() and not self.editor.active and mode.progress or 0
    if self:PanelHidden("compass") then progress = 1 end
    if progress > 0 then
        mode.compassAlpha = mode.compassAlpha or frame:GetAlpha()
        frame:SetAlpha(mode.compassAlpha * (1 - progress))
    elseif mode.compassAlpha then
        frame:SetAlpha(mode.compassAlpha)
        mode.compassAlpha = nil
    end
end

function playerLayout:ApplyModeVisibility()
    local mode, locked = self.mode, self:IsMode()
    local progress = locked and mode.progress or 0
    indicatorLayout.target:ApplyLayout()
    local editing = locked and self.editor.active
    local exploration = editing and 1 or 1 - progress
    local opacity = settings.opacity / 100
    indicators.control:SetAlpha(opacity * exploration)
    indicators.control:SetHidden(not ticking or not self:ShowUpkeepPanel())
    local monitor = self.performanceMonitor
    local visible = settings.enabled and settings.showPerformanceMonitor and monitor.presentationShown
        and not self:PanelHidden("performance") and self:ShowsForCombat(settings.performanceCombatVisibility)
    local replacesNative = not not (settings.hideDefaultPerformanceMeter and visible)
    if PERFORMANCE_METER_FRAGMENT and monitor.replacesNative ~= replacesNative then
        PERFORMANCE_METER_FRAGMENT:SetHiddenForReason(ADDON, replacesNative, 0, 0)
        monitor.replacesNative = replacesNative
    end
    local wasHidden = monitor.control:IsHidden()
    local hidden = not ticking or not visible
    monitor.control:SetAlpha(opacity)
    monitor.control:SetHidden(hidden)
    if wasHidden and not hidden then self:UpdatePerformanceMonitor(GetFrameTimeSeconds(), true) end
    if locked and ticking and wasHidden ~= hidden then groupLayout:PositionFrames() end
    cursorHotkey.control:SetHidden(not ticking or not settings.showCursorHotkey or IsInGamepadPreferredMode()
        or not self:ShowsForCombat(settings.cursorCombatVisibility))
    hud.questTracker:SetModeFade(self:PanelHidden("journal") and 0 or exploration)
    local lootFade = 0
    if locked then
        lootFade = exploration
    elseif settings.showLootLog and self:ShowsForCombat(settings.lootCombatVisibility) then
        lootFade = 1
    end
    if self:PanelHidden("loot") then lootFade = 0 end
    self.lootLog.panel:SetAlpha(opacity * lootFade)
    self.lootLog:SetVisible(ticking and lootFade > 0)
    self:FadeModeCompass()
    matrix.UpdateCombatChat()

    local modeScale = self.panels:ModeScale()
    local mapProgress = self:PanelHidden("minimap") and 1 or editing and 0 or progress
    if locked ~= self.panels.geurtsyMode or mapProgress ~= self.panels.geurtsyProgress or modeScale ~= self.panels.geurtsyScale then
        self.panels.geurtsyMode, self.panels.geurtsyProgress, self.panels.geurtsyScale = locked, mapProgress, modeScale
        CALLBACK_MANAGER:FireCallbacks("GeurtsESOBeastModeChanged", locked, mapProgress, modeScale)
    end
    self.editor:UpdateHandles()
end

function playerLayout:SyncMode(animate, inCombat)
    local mode = self.mode
    local active = self:IsMode() and ticking
    if inCombat == nil and active then inCombat = IsUnitInCombat(PLAYER) end
    if self.editor.active then inCombat = self.editor.preview else inCombat = inCombat or mode.debugCombat end
    local target = active and inCombat and 1 or 0
    if animate and target == mode.target then return end
    EVENT_MANAGER:UnregisterForUpdate(mode.updateName)
    mode.target = target
    local duration = settings.geurtsyTransitionMs / 1000 * math.abs(target - mode.progress)
    if not animate or not active or duration <= 0 then
        mode.progress = target
        self:ApplyModeVisibility()
        return
    end
    local from, start = mode.progress, GetFrameTimeSeconds()
    nextDetailRefresh = 0
    Refresh()
    EVENT_MANAGER:RegisterForUpdate(mode.updateName, 0, function()
        local fraction = Clamp((GetFrameTimeSeconds() - start) / duration, 0, 1)
        mode.progress = mode.Mix(from, target, alertResize.Ease(fraction))
        self:PositionModePanels()
        for index = 1, groupLayout.size do
            local row = groupRows[index]
            groupLayout.SizePlayerCard(row, true)
            groupLayout.FadeModeContent(row)
        end
        if groupLayout.companionVisible then
            groupLayout:SizeCompanion(groupLayout.companion)
            groupLayout.FadeModeContent(groupLayout.companion)
        end
        groupLayout:PositionFrames()
        self:ApplyModeVisibility()
        if fraction == 1 then EVENT_MANAGER:UnregisterForUpdate(mode.updateName) end
    end)
end

function playerLayout:RefreshFreeLookBinding(migrate)
    local layer, category, action = GetActionIndicesFromName("GAME_CAMERA_MOUSE_FREE_LOOK")
    self.freeLookBoundToAlt = false
    if not layer then return end

    local boundCategory, boundAction, boundSlot = GetBindingIndicesFromKeys(layer, KEY_ALT,
        KEY_INVALID, KEY_INVALID, KEY_INVALID, KEY_INVALID)
    self.freeLookBoundToAlt = boundCategory == category and boundAction == action
    if self.freeLookBoundToAlt or not migrate or not boundSlot or not self:IsMode() then return end

    -- Move the existing Alt shortcut to the native camera action without replacing another FreeLook key.
    local oldLayer, oldCategory, oldAction = GetActionIndicesFromName("GEURTS_WOODLAND_FREELOOK_FOV")
    if layer ~= oldLayer or boundCategory ~= oldCategory or boundAction ~= oldAction then return end
    for slot = 1, GetMaxBindingsPerAction() do
        if GetActionBindingInfo(layer, category, action, slot) == KEY_INVALID then
            local moved = CallSecureProtected("UnbindKeyFromAction", oldLayer, oldCategory, oldAction, boundSlot)
            if not moved or GetActionBindingInfo(oldLayer, oldCategory, oldAction, boundSlot) == KEY_ALT then return end
            CallSecureProtected("BindKeyToAction", layer, category, action, slot, KEY_ALT,
                KEY_INVALID, KEY_INVALID, KEY_INVALID, KEY_INVALID)
            self.freeLookBoundToAlt = GetActionBindingInfo(layer, category, action, slot) == KEY_ALT
            if not self.freeLookBoundToAlt then
                CallSecureProtected("BindKeyToAction", oldLayer, oldCategory, oldAction, boundSlot, KEY_ALT,
                    KEY_INVALID, KEY_INVALID, KEY_INVALID, KEY_INVALID)
            end
            return
        end
    end
end

function playerLayout:UpdateFreeLookAlt()
    local held = self.freeLookBoundToAlt and ticking and self:IsMode() and DoesGameHaveFocus()
        and IsAltKeyDown() and IsGameCameraActive() and not IsGameCameraUIModeActive()
        and not hud.chatBox:IsEditing()
        and not (KEYBOARD_CHAT_SYSTEM and KEYBOARD_CHAT_SYSTEM:IsTextEntryOpen())
    held = not not held
    if held == self.freeLookAltHeld then return end
    self.freeLookAltHeld = held
    self:SetFreeLookFov(held or self.freeLookShortcutHeld)
end

function playerLayout:ReleaseFreeLookFov()
    self.freeLookAltHeld, self.freeLookShortcutHeld = false, false
    self:SetFreeLookFov(false)
end

function playerLayout:SetFreeLookFov(held)
    local camera, fieldOfView = SETTING_TYPE_CAMERA, CAMERA_SETTING_THIRD_PERSON_FIELD_OF_VIEW
    local minimum = 35 -- ESO displays this camera slider value as 70.
    if not held then
        local previous = self.freeLookPreviousFov
        self.freeLookPreviousFov = nil
        if previous and tonumber(GetSetting(camera, fieldOfView)) == minimum then
            SetSetting(camera, fieldOfView, previous)
        end
        return
    end

    if self.freeLookPreviousFov or not ticking or not self:IsMode()
        or not IsGameCameraActive() or IsGameCameraUIModeActive() then return end
    local previous = GetSetting(camera, fieldOfView)
    local current = tonumber(previous)
    if not current or current <= minimum then return end
    self.freeLookPreviousFov = previous
    SetSetting(camera, fieldOfView, tostring(minimum))
end

local function UpdateRunning()
    local shouldTick = settings.enabled and activeCharacter and sceneShowing
    if not shouldTick or not playerLayout:IsMode() then
        if playerLayout.editor.active then playerLayout.editor:SetActive(false) end
        playerLayout:ReleaseFreeLookFov()
    end
    playerLayout.interaction:ConfigureTravel(settings.enabled and activeCharacter and (settings.showSkills or playerLayout:IsMode())
        and settings.showCustomTravelConfirmation and settings.interactionPlacement ~= "off")
    hud.questTracker:SetHUDState(activeCharacter, shouldTick and (playerLayout:IsMode() or playerLayout:ShowsForCombat(settings.questCombatVisibility)))
    local changed = shouldTick ~= ticking
    ticking = shouldTick
    matrix.UpdateChatFrame()
    playerLayout:SyncMode(false)
    if not changed then return end
    playerLayout.trace.Event("renderer", ticking == true)
    if ticking then
        nextDetailRefresh = 0
        Refresh()
        EVENT_MANAGER:RegisterForUpdate(ADDON, 125, Refresh)
    else
        EVENT_MANAGER:UnregisterForUpdate(ADDON)
        hud.quickslotPicker:Close()
        playerLayout.interaction:UpdateHud(false)
        nativePanels:Update()
        matrix.UpdateCompass()
        alertResize.Stop()
        alertResize.ResetResources()
        ClearSkillPresses()
        skillMotion.Reset()
        CloseHoveredTooltip()
        hoveredSlot = nil
        playerWindow:SetHidden(true)
        groupWindow:SetHidden(true)
        indicators.control:SetHidden(true)
        indicatorLayout.target.control:SetHidden(true)
        playerLayout.resourceWarning:Hide()
    end
end

function playerLayout.SuspendForTransition(event)
    playerLayout.trace.Event("transition-suspend", event)
    EVENT_MANAGER:UnregisterForUpdate(playerLayout.transition.updateName)
    activeCharacter = false
    playerLayout.mode.debugCombat = nil
    playerLayout.interaction:ClosePlayerDialog()
    indicatorLayout.target:Forget()
    hud.questTravel.Suspend()
    UpdateRunning()
    StopGroupPreview()
    StopSkillPreview()
    StopPlayerAlertPreview()
end

function playerLayout.ResumeAfterTransition()
    playerLayout.trace.Event("transition-activation")
    if activeCharacter then playerLayout.SuspendForTransition() end
    local transition = playerLayout.transition
    EVENT_MANAGER:UnregisterForUpdate(transition.updateName)
    local resumeAt = GetFrameTimeMilliseconds() + transition.settleMs
    EVENT_MANAGER:RegisterForUpdate(transition.updateName, 50, function()
        local now = GetFrameTimeMilliseconds()
        if not IsPlayerActivated() or SCENE_MANAGER.isLoadingScreenShown then
            resumeAt = now + transition.settleMs
            return
        end
        if now < resumeAt then return end
        EVENT_MANAGER:UnregisterForUpdate(transition.updateName)
        activeCharacter = true
        playerLayout:RefreshFreeLookBinding(true)
        playerLayout.inCombat = IsUnitInCombat(PLAYER)
        playerLayout.trace.Event("transition-resumed")
        UpdateRunning()
    end)
end

function playerLayout.CopyDefault(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, child in pairs(value) do copy[key] = playerLayout.CopyDefault(child) end
    return copy
end

function playerLayout:BindPanelPositions()
    local panels = self.panels
    local function RedrawPlayer() self:PositionPanels() end

    local lootLog = self.lootLog
    local function AnchorLootLog() lootLog:Anchor() end
    local lootTarget = panels:PositionTarget(lootLog.panel, "lootLogPosition", AnchorLootLog)
    panels:EnableResize(lootTarget, "loot", AnchorLootLog)
    lootTarget.resizeHeight = function(delta) return lootLog:ResizeHeight(delta) end
    lootTarget.resetSize = function()
        settings.lootLogHeight = nil
        lootLog:LayoutHeight()
    end
    panels:Bind(lootLog.panel, lootTarget)
    panels:AddCorners(lootLog.panel)

    local function SectionTarget(id, control)
        local target = panels:OffsetTarget(control, self.sections[id], RedrawPlayer, playerWindow, self)
        panels:EnableResize(target, id, RedrawPlayer)
        return target
    end
    local buffs = SectionTarget("buffs", playerBuffs.control)
    panels:Bind(playerName, buffs)
    panels:Bind(playerBuffs.control, buffs)
    panels:AddCorners(playerBuffs.control)
    panels:AddCorners(playerName)

    local attributes = SectionTarget("attributes", resources.background)
    panels:Bind(resources.background, attributes)
    panels:Bind(resources.control, attributes)
    panels:AddCorners(resources.background)
    panels:AddCorners(resources.control)
    local abilities = SectionTarget("abilities", skillPanel)
    panels:Bind(skillPanel, abilities)
    panels:Bind(skillBars.active.control, abilities)
    panels:Bind(skillBars.back.control, abilities)
    panels:AddCorners(skillPanel)
    local quickslot = SectionTarget("quickslots", quickslots.background)
    panels:Bind(quickslots.background, quickslot)
    panels:Bind(quickslots.control, quickslot)
    panels:AddCorners(quickslots.background)

    local standalone = panels:PositionTarget(self.interaction.control, "interactionPosition", RedrawPlayer)
    panels:EnableResize(standalone, "interaction", RedrawPlayer)
    panels:AddCorners(self.interaction.control)
    panels:Bind(self.interaction.control, function()
        local placement = self:InteractionPlacement()
        if placement == "standalone" then return standalone end
        return placement == "attributes" and attributes or abilities
    end)

    local group = panels:OffsetTarget(groupWindow,
        {x = "groupLeft", y = "groupTop", defaultX = DEFAULTS.groupLeft, defaultY = DEFAULTS.groupTop},
        function() groupLayout:AnchorWindow() end)
    panels:EnableResize(group, "group", function() groupLayout:PositionFrames() end)
    group.measure = function()
        local rows = {groupLayout.commands}
        for index = 1, groupLayout.size do rows[#rows + 1] = groupRows[index].background end
        if groupLayout.size > 0 and groupLayout.companionVisible then
            rows[#rows + 1] = groupLayout.companion.background
        end
        return panels.MeasureControls(rows)
    end
    groupLayout.dragTarget = group
    panels:Bind(groupWindow, group)
    panels:Bind(groupLayout.commands, group)
    panels:AddCorners(groupWindow)

    local upkeep = panels:PositionTarget(indicators.control, "indicatorPosition", AnchorIndicators)
    panels:EnableResize(upkeep, "upkeep", AnchorIndicators)
    panels:Bind(indicators.control, upkeep)
    panels:AddCorners(indicators.control)

    local function AnchorCursor() cursorHotkey:Anchor() end
    local cursor = panels:PositionTarget(cursorHotkey.control, "cursorKeyPosition", AnchorCursor)
    panels:EnableResize(cursor, "cursor", AnchorCursor)
    panels:Bind(cursorHotkey.control, cursor)
    panels:AddCorners(cursorHotkey.control)

    local tracker = panels:PositionTarget(hud.questTracker.panel, "questTrackerPosition",
        function() hud.questTracker:Anchor() end, function(position) hud.questTracker:SetPosition(position) end)
    tracker.resetSize = function()
        settings.questTrackerDimensions = self.CopyDefault(DEFAULTS.questTrackerDimensions)
        hud.questTracker:Refresh()
    end
    hud.questTracker.layoutTarget = tracker
    panels:Bind(hud.questTracker.panel, tracker)

    local monitor = self.performanceMonitor.control
    local function AnchorMonitor() self:PositionPerformanceMonitor() end
    local performance = panels:PositionTarget(monitor, "performanceMonitorPosition", AnchorMonitor)
    self.performanceMonitor.layoutTarget = performance
    panels:EnableResize(performance, "performanceMonitor", AnchorMonitor)
    panels:Bind(monitor, performance)
    panels:AddCorners(monitor)

    local function LayoutMinimapStack() self:LayoutMinimapStack() end
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastMinimapAvailable", LayoutMinimapStack)
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastMinimapLayoutChanged", LayoutMinimapStack)
end

function playerLayout:EditGeurtsyLayout(preview)
    if not self:IsMode() or not ticking then return end
    if preview then
        if not self.editor.active then return end
        self.editor:SwitchPreview()
    else
        self.editor:SetActive(not self.editor.active, self.mode.target == 1)
    end
    hud.quickslotPicker:Close()
    self:SyncMode(false)
    ApplySettings()
    self.editor:UpdateHandles()
end

function playerLayout:CreateLayoutEditor()
    local editor = self.editor
    editor:Initialize(root, settings, CreateHudButton, function()
        matrix.PositionIndicators()
        matrix.AnchorCompass()
        AnchorIndicators()
        indicatorLayout.target:ApplyLayout()
        self:LayoutMinimapStack()
        self:ApplyModeVisibility()
        nextDetailRefresh = 0
        Refresh()
    end)
    editor:CreateToolbar(function() self:EditGeurtsyLayout() end, function() self:EditGeurtsyLayout(true) end)
    local function PanelSize(target, point, axis, direction, key, label, centered)
        editor:Bind(target, point, axis, direction, label, nil,
            function(size) editor:Set(key, axis, size) end, centered)
    end
    local function ReadMap() return not self:PanelHidden("minimap") and _G.GeurtsESOBeastMinimapWindow end
    local function ReadLoot() return self.lootLog.panel end
    local function ReadJournal() return hud.questTracker.panel end
    local function ReadCommands() return groupLayout.commands end
    local function ReadPerformance() return not self:PanelHidden("performance") and self.performanceMonitor.control end
    local function ReadCompanion()
        return groupLayout.companionVisible and not self:PanelHidden("companion") and groupLayout.companion.background
    end
    local function ReadChat() return not self:PanelHidden("chat") and matrix.VisibleChatFrame() end
    local function ReadCompass()
        if self:PanelHidden("compass") then return end
        return matrix.compass.active and matrix.compass.panel or matrix.compass.available and ZO_CompassFrame
    end
    local function ReadUpkeep() return indicators.control end
    local function ReadTarget() return indicatorLayout.target.control end
    local function ReadGroup() return groupLayout.groupBounds end
    for _, target in ipairs({ReadPerformance, ReadCommands, ReadCompanion, ReadGroup, ReadChat}) do
        PanelSize(target, RIGHT, true, 1, "columns", "Resize both columns")
    end
    for _, target in ipairs({ReadLoot, ReadJournal, ReadMap}) do
        PanelSize(target, LEFT, true, -1, "columns", "Resize both columns")
    end
    PanelSize(ReadPerformance, BOTTOM, false, 1, "performanceHeight", "Performance height")
    PanelSize(ReadCommands, BOTTOM, false, 1, "commandsHeight", "Group Commands height")
    PanelSize(ReadCompanion, BOTTOM, false, 1, "companionHeight", "Companion height")
    PanelSize(ReadGroup, BOTTOM, false, 1, "groupHeight", "Maximum group height")
    PanelSize(ReadChat, TOP, false, -1, "chatHeight", "Chat height")
    PanelSize(ReadLoot, BOTTOM, false, 1, "lootHeight", "Resize Loot Log against Journal")
    PanelSize(ReadMap, TOP, false, -1, "minimapHeight", "Resize Minimap against Journal")
    editor:Bind(ReadJournal, BOTTOMRIGHT, false, 1, "Resize Journal against Minimap", function()
        return editor:PanelExtent(_G.GeurtsESOBeastMinimapWindow or ReadLoot(), false)
    end, function(size, neighborHeight, journalHeight)
        editor:Set(_G.GeurtsESOBeastMinimapWindow and "minimapHeight" or "lootHeight", false, neighborHeight + journalHeight - size)
    end, false, -30)
    for _, item in ipairs({{ReadCompass, "compass", "Compass"}, {ReadUpkeep, "upkeep", "Upkeep"},
            {ReadTarget, "target", "Target"}}) do
        PanelSize(item[1], RIGHT, true, 1, item[2] .. "Width", item[3] .. " width", true)
        PanelSize(item[1], BOTTOM, false, 1, item[2] .. "Height", item[3] .. " height")
    end

    local buffBounds = Backdrop(playerWindow, 1, 1, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(buffBounds)
    buffBounds:SetHidden(true)
    local buffTitle = Label(buffBounds, 60, 17, 0, 0, 12, COLORS.gold, TEXT_ALIGN_CENTER, true, true)
    buffTitle:SetAnchorFill(buffBounds)
    buffTitle:SetText("Buffs")
    editor.buffBounds, editor.buffTitle = buffBounds, buffTitle
    local function ProfileSize(target, point, axis, direction, key, combatKey, title, centered, maximum)
        local function ReadKey() return editor.preview and combatKey or key end
        editor:Bind(target, point, axis, direction, title, function()
            return editor:ProfileValue(editor.preview, ReadKey(), key)
        end, function(size, value, start)
            editor:SetProfileValue(editor.preview, ReadKey(), Clamp(math.floor(value * size / start + 0.5), 35, maximum or 200))
        end, centered)
    end
    local function BindWidth(target, point, direction, key, combatKey, label, centered)
        editor:Bind(target, point, true, direction, label, nil, function(size)
            editor:SetProfileDimension(editor.preview, editor.preview and combatKey or key, true, size)
        end, centered)
    end
    local function InCombatPreview() return editor.preview end
    local function ReadAbilities() return skillPanel end
    local function ReadAttributes() return not self:PanelHidden("attributes") and resources.background end
    local function ReadQuickslots() return quickslots.background end
    local function ReadBuffs() return buffBounds end
    BindWidth(ReadAbilities, LEFT, -1, "explorationRowWidth", "abilityRowWidth", "Ability width", InCombatPreview)
    BindWidth(ReadAttributes, RIGHT, 1, "explorationRowWidth", "attributeRowWidth", "Attributes width", InCombatPreview)
    ProfileSize(ReadAbilities, TOP, false, -1, "geurtsyAbilityAttributeHeightPercent", "abilityHeight", "Ability height")
    ProfileSize(ReadAttributes, TOP, false, -1, "geurtsyAbilityAttributeHeightPercent", "attributeHeight", "Attributes height")
    BindWidth(ReadQuickslots, RIGHT, 1, "quickslotWidth", "quickslotWidth", "Quick Slot width", true)
    editor:Bind(ReadQuickslots, TOP, false, -1, "Quick Slot height", nil, function(size)
        editor:SetProfileDimension(editor.preview, "quickslotHeight", false, size)
    end)
    BindWidth(ReadBuffs, RIGHT, 1, "buffWidth", "buffWidth", "Buff width", true)
    ProfileSize(ReadBuffs, TOP, false, -1, "geurtsyBuffHeightPercent", "geurtsyBuffHeightPercent", "Buff height")
    for _, panel in ipairs({
        {"performance", "Performance", ReadPerformance}, {"commands", "Group Commands", ReadCommands},
        {"companion", "Companion", ReadCompanion}, {"group", "Group", ReadGroup}, {"chat", "Chat", ReadChat},
        {"loot", "Loot Log", ReadLoot}, {"journal", "Journal", ReadJournal}, {"minimap", "Minimap", ReadMap},
        {"compass", "Compass", ReadCompass}, {"upkeep", "Upkeep", ReadUpkeep}, {"target", "Target", ReadTarget},
        {"buffs", "Buffs", ReadBuffs}, {"quickslots", "Quick Slots", ReadQuickslots},
        {"abilities", "Abilities", ReadAbilities}, {"attributes", "Attributes", ReadAttributes},
    }) do
        editor:RegisterPanel(unpack(panel))
    end
end

local function CreateUI()
    root = WM:CreateTopLevelWindow(ADDON .. "Root")
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)
    root:SetHidden(true)

    local healthWidth = HealthSectionWidth()
    local resourceWidth = ResourceLayoutWidth(healthWidth)
    local playerWidth = resourceWidth + 2 * PLAYER_INSET
    local dockWidth = SkillRowWidth(ACTIVE_SLOT_SIZE) + 2 * SKILL_PANEL_PADDING
    playerWindow = Control(root, CT_CONTROL, playerWidth, 218, 0, 0)
    playerWindow:SetClampedToScreen(true)
    playerWindow:SetHidden(true)

    playerName = Label(playerWindow, playerWidth, PLAYER_NAME_HEIGHT, 0, 0, 17, COLORS.gold, TEXT_ALIGN_CENTER, true)
    AnchorControl(playerName, TOP, playerWindow, 0, 0)
    local buffWidth = 420
    playerBuffs = CreateBuffs(playerWindow, 12, 28, buffWidth, 0, PLAYER_NAME_HEIGHT, true, 2)
    resources = CreateAttributePanel(playerWindow)
    AttachHudTooltip({frame = resources.control, tooltipSetting = "enabled", getText = playerLayout.AttributeTooltip})
    AttachHudTooltip({frame = resources.background, tooltipSetting = "enabled", getText = playerLayout.AttributeTooltip})
    playerLayout.resourceWarning:Create()
    local health = resources.primary[2]
    local track = health.meter.track
    local flash = CreateCapsule(track.control, healthWidth, track.height, 0, 0, true)
    for _, slice in ipairs({ flash.left, flash.middle, flash.right }) do
        slice:SetDrawLayer(DL_OVERLAY)
        slice:SetColor(1, 0.36, 0.30, 1)
    end
    flash.control:SetHidden(true)
    health.damageFlash = flash
    skillPanel = Backdrop(playerWindow, dockWidth, 1, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(skillPanel)
    skillPanel:SetMouseEnabled(false)
    skillPanel:SetHidden(true)
    skillBars = { back = CreateSkillRow(playerWindow, 38), active = CreateSkillRow(playerWindow, ACTIVE_SLOT_SIZE) }
    local panelStyle = {
        Control = Control, Backdrop = Backdrop, Label = Label, Width = SetLayoutWidth,
        Color = SetThemedColor, Anchor = AnchorControl, Button = CreateHudButton, Hover = matrix.AddButtonHover,
        RoundPanel = matrix.RoundPanel, SetLabelSize = matrix.SetLabelSize,
        ThemeColor = ThemeColor, Caption = matrix.Caption,
        Pulse = matrix.PulsePanel, pulseScale = matrix.panelPulseScale, colors = COLORS,
    }
    playerLayout.interaction:Initialize(playerWindow, skillPanel, panelStyle, settings)
    hud.deathRecap:Initialize(panelStyle, ReadShield, ReadEquipmentCondition)
    hud.boons.Initialize(panelStyle)
    hud.questTravel.Initialize(panelStyle, function()
        return settings.enabled and settings.showWayshrineQuestPicker
    end)
    quickslots = CreateQuickslots(playerWindow)
    hud.quickslotPicker:Initialize(root, {
        Control = Control, Backdrop = Backdrop, Label = Label, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, SetLabelSize = matrix.SetLabelSize, colors = COLORS,
    }, settings)
    hud.consumables:Initialize(root, panelStyle)
    hud.equipmentRepair:Initialize(root, panelStyle, ReadEquipmentCondition)
    HUD_UI_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDING then
            hud.quickslotPicker:Close()
            indicatorLayout.CloseShortcuts()
        end
    end)
    for _, callback in ipairs({"OnKeybindingSet", "OnKeybindingCleared", "OnKeybindingsLoaded", "OnInputLanguageChanged"}) do
        KEYBINDINGS_MANAGER:RegisterCallback(callback, function()
            playerLayout:RefreshFreeLookBinding(false)
            RefreshQuickslotBindings()
            hud.quickslotPicker:UpdateBinding()
            for _, refresh in pairs(playerLayout.refreshHotkeyLabels or {}) do refresh() end
        end)
    end
    local moveWidth, moveHeight, moveInset = 56, 34, 8
    quickslots.moveGutter = moveWidth + moveInset
    quickslots.background = Backdrop(playerWindow, dockWidth, quickslots.height + 10, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(quickslots.background)
    quickslots.background:SetMouseEnabled(false)
    quickslots.background:SetHidden(true)
    quickslots.moveHandle = Control(quickslots.background, CT_CONTROL, moveWidth, moveHeight, 0, 0)
    AnchorControl(quickslots.moveHandle, LEFT, quickslots.background, moveInset, 0)
    quickslots.moveHandle:SetDrawLayer(DL_CONTROLS)
    quickslots.moveHandle:SetMouseEnabled(true)
    local moveFace = Backdrop(quickslots.moveHandle, moveWidth, moveHeight, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(moveFace, 4, false)
    local moveLabel = Label(quickslots.moveHandle, moveWidth, moveHeight, 0, 0, 12, COLORS.gold, TEXT_ALIGN_CENTER, true, true)
    moveLabel:SetDrawLayer(DL_TEXT)
    matrix.Caption(moveLabel, "Move")
    local function RestyleMoveHandle()
        SetThemedColor(moveLabel, COLORS.gold)
    end
    quickslots.moveHandle:SetHandler("OnMouseEnter", function() SetThemedColor(moveLabel, COLORS.text) end)
    quickslots.moveHandle:SetHandler("OnMouseExit", RestyleMoveHandle)
    quickslots.moveHandle:SetHandler("OnEffectivelyHidden", RestyleMoveHandle)

    groupWindow = Control(root, CT_CONTROL, GROUP_WIDTH, groupLayout.minimumHeight, 0, 0)
    groupWindow:SetHidden(true)
    groupHeading = Label(groupWindow, GROUP_CARD_WIDTH, 20, 0, 0, 15, COLORS.gold, nil, true)
    groupLayout:CreateCommands()
    CreateIndicators()
    indicatorLayout.target:Create()
    playerLayout:CreatePerformanceMonitor()
    cursorHotkey:Initialize(root, playerName, function()
        settings.showCursorHotkey = false
        UpdateRunning()
    end)
    hud.questTracker:Initialize(root, settings, {
        Control = Control, Backdrop = Backdrop, Label = Label, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, Color = SetThemedColor, Anchor = AnchorControl, colors = COLORS,
    }, function() playerLayout:ExpandRightPanel("journal") end)
    playerLayout.panels:Initialize(root, settings, {
        Backdrop = Backdrop, Button = CreateHudButton, RoundPanel = matrix.RoundPanel, colors = COLORS,
    }, DEFAULTS)
    playerLayout.lootLog:Initialize(root, settings, {
        Control = Control, Backdrop = Backdrop, Label = Label, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, Color = SetThemedColor, Anchor = AnchorControl, colors = COLORS,
        Pulse = matrix.PulsePanel, pulseScale = matrix.panelPulseScale,
    }, function() playerLayout:ExpandRightPanel("loot") end)
    hud.chatBox:Initialize(root, settings, {
        Control = Control, Backdrop = Backdrop, Button = CreateHudButton, Label = Label, Color = SetThemedColor,
        Hover = matrix.AddButtonHover,
        Anchor = AnchorControl, RoundPanel = matrix.RoundPanel, colors = COLORS, font = matrix.font,
        panels = playerLayout.panels, Inset = playerLayout.HudEdgeInset,
        DockWidth = function() return playerLayout:SideColumnWidth() end,
        IsLayoutHidden = function() return playerLayout:PanelHidden("chat") end,
        DockHeight = function(height) return math.max(65, playerLayout.editor:Get("chatHeight", false, height)) end,
        DockHeightLimit = function() return groupLayout:ChatHeightLimit() end,
    })
    hud.combatChat:Initialize(root, settings, {
        Control = Control, Backdrop = Backdrop, Label = Label, Anchor = AnchorControl,
        RoundPanel = matrix.RoundPanel, SetLabelSize = matrix.SetLabelSize, Ease = alertResize.Ease, colors = COLORS,
    })
    playerLayout:CreateLayoutEditor()
    playerLayout:BindPanelPositions()
    root:SetHandler("OnUpdate", function()
        matrix.UpdateCompass()
        playerLayout:UpdateFreeLookAlt()
    end)
    skillMotion.CreateFloatLane()
    local fragment = ZO_HUDFadeSceneFragment:New(root)
    fragment:RegisterCallback("StateChange", function(_, newState)
        sceneShowing = newState == SCENE_FRAGMENT_SHOWING or newState == SCENE_FRAGMENT_SHOWN
        UpdateRunning()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function SetOption(key, value)
    playerLayout.trace.Event("setting", key, value)
    settings[key] = value
    if key == "geurtsyChatHeightPercent" then
        playerLayout.editor.saved.sizes.chatHeight = nil
        playerLayout.editor:Save()
    end
    if key == "geurtsyMode" or key == "enabled" then
        if not playerLayout:IsMode() then
            playerLayout.mode.debugCombat = nil
            if playerLayout.editor.active then playerLayout.editor:SetActive(false, false) end
        end
        playerLayout:RefreshFreeLookBinding(true)
    end
    if key == "skillExpiryAlertScope" or key == "skillExpiryCombatVisibility"
        or key == "showSkillAlertHotkey" or key == "showSkillAlertElapsed" then
        skillMotion.StopFloats()
    end
    if (key == "lockHudLayout" and value) or (key == "geurtsyMode" or key == "enabled") and playerLayout:IsMode() then
        playerLayout.panels:FinishDrag(false)
        playerLayout.panels:CloseMenu()
        hud.questTracker:FinishResize(false)
    end
    UpdateRunning()
    ApplySettings()
    UpdateGroupPreview()
    UpdateSkillPreview()
    UpdatePlayerAlertPreview()
end

function hud.RunHotkey(id, held)
    if id == "FREELOOK_FOV" then
        playerLayout.freeLookShortcutHeld = held and ticking and playerLayout:IsMode()
        playerLayout:SetFreeLookFov(playerLayout.freeLookShortcutHeld or playerLayout.freeLookAltHeld)
        return
    end
    if not settings or not activeCharacter then return end
    if id == "SETTINGS" then
        playerLayout:OpenSettings()
        return
    end
    if id == "MINIMAP" then
        if GeurtsESOBeastMinimap_ToggleVisibility then GeurtsESOBeastMinimap_ToggleVisibility() end
        return
    end
    for _, shortcut in ipairs(playerLayout.hotkeys) do
        if shortcut.id == id and shortcut.key then
            SetOption(shortcut.key, not settings[shortcut.key])
            break
        end
    end
end

function playerLayout:OpenSettings()
    if not self.settingsMenuId then return false end
    local function SelectSettings()
        local gameMenu = ZO_GameMenu_InGame.gameMenu
        local settingsNode = gameMenu.headerControls[GetString(SI_GAME_MENU_SETTINGS)]
        for _, node in ipairs(settingsNode and settingsNode:GetChildren() or {}) do
            local entry = node:GetData()
            if entry and entry.id == self.settingsMenuId then
                node:GetTree():SelectNode(node)
                break
            end
        end
    end
    if SCENE_MANAGER:GetScene("gameMenuInGame"):GetState() == SCENE_SHOWN then
        SelectSettings()
    else
        SCENE_MANAGER:CallWhen("gameMenuInGame", SCENE_SHOWN, SelectSettings)
        SCENE_MANAGER:Show("gameMenuInGame")
    end
    return true
end

function playerLayout:ReadCompanionAddons()
    local addons = {
        {name = "Geurts Tools", title = "Geurts Build Snapshot", id = "GeurtsBuildSnapshot", bundled = true,
            openStandalone = SLASH_COMMANDS["/geurtsbuild"] and function()
                hud.settingsMenu.Open("GeurtsBuildSnapshot")
            end},
        {name = "Minimap", title = "Geurts ESOBeast Minimap", id = "GeurtsESOBeastMinimap", bundled = true,
            openStandalone = SLASH_COMMANDS["/beastmapsettings"]},
        {name = "Video Performance", title = "Geurts ESOBeast Performance", id = "GeurtsESOBeastPerformance",
            settingsLocation = "Open ESO Settings > Video and hover a video option to read its performance details."},
    }
    local known = {}
    for _, addon in ipairs(addons) do known[addon.id] = addon end

    local registered = GeurtsESOBeastSettingsProviders or {}
    for id, details in pairs(registered) do
        if type(id) == "string" and id ~= ADDON and not known[id]
            and type(details) == "table" and type(details.title) == "string" then
            local addon = {id = id, title = details.title, name = details.name or details.title,
                description = details.description}
            known[id] = addon
            addons[#addons + 1] = addon
        end
    end

    local manager = GetAddOnManager()
    for index = 1, manager:GetNumAddOns() do
        local id, title, _, description, enabled, state = manager:GetAddOnInfo(index)
        if type(id) == "string" and id ~= ADDON then
            title = (title or id):gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", ""):gsub("^%s*!?%s*", "")
            if title == "" then title = id end
            local provider = registered[id]
            local addon = known[id]
            if not addon and (provider or id == "GeurtsXPChat"
                or id:match("^GeurtsESOBeast") or title:match("^Geurts%s+ESO%s*Beast")) then
                local shortName = title:gsub("^Geurts%s+ESO%s*Beast%s*", "")
                if shortName == "" then shortName = title end
                addon = {id = id, name = shortName, title = title}
                known[id] = addon
                addons[#addons + 1] = addon
            end
            if addon then
                addon.installed, addon.enabled, addon.state = true, enabled, state
                addon.description = description or addon.description
                if id == "GeurtsXPChat" then
                    addon.openStandalone = function() hud.settingsMenu.Open(id) end
                end
                provider = type(provider) == "table" and provider or _G[id .. "Settings"]
                if type(provider) == "table" and enabled ~= false then
                    addon.provider = provider
                    if type(provider.name) == "string" then addon.name = provider.name end
                    if type(provider.OpenStandalone) == "function" then addon.openStandalone = provider.OpenStandalone end
                    if type(provider.settingsLocation) == "string" then addon.settingsLocation = provider.settingsLocation end
                end
            end
        end
    end
    table.sort(addons, function(left, right)
        if left.name == right.name then return left.id < right.id end
        return left.name < right.name
    end)
    return addons
end

function playerLayout:BuildCompanionSettings(addon)
    local name, title = addon.name, addon.title
    local category = {name = name, controls = {
        { type = "description",
            text = name .. " requires the separate " .. title .. " add-on. Install and enable it to use these features." },
    }}
    local controls, provider = category.controls, addon.provider
    if type(addon.description) == "string" and addon.description:match("%S") then
        controls[#controls + 1] = {type = "description", text = addon.description}
    end
    local ok, options
    if provider and type(provider.GetControls) == "function" then
        ok, options = pcall(provider.GetControls)
        if not ok then self.trace.Event("companion-settings", addon.id, tostring(options)) end
    end
    if ok and type(options) == "table" and #options > 0 then
        local function AppendControls(destination, settings)
            for _, option in ipairs(settings) do
                if option.type == "submenu" then
                    destination[#destination + 1] = {type = "header", name = option.name}
                    AppendControls(destination, option.controls)
                else
                    destination[#destination + 1] = option
                end
            end
        end
        category.status = "Settings available here."
        local advanced
        for _, option in ipairs(options) do
            if option.type == "submenu" and option.name == "Advanced" then
                advanced = advanced or {name = name, controls = {}}
                AppendControls(advanced.controls, option.controls)
            elseif option.type == "submenu" then
                controls[#controls + 1] = {type = "header", name = option.name}
                AppendControls(controls, option.controls)
            else
                controls[#controls + 1] = option
            end
        end
        return category, advanced
    end

    local status, guidance, openStandalone
    if not addon.installed then
        status = "Install required."
        guidance = "Install " .. title .. " separately, enable it in ESO's Add-Ons menu, and reload the UI."
        if addon.bundled then
            guidance = "Run the ESO Beast installer or extract the " .. addon.id
                .. " ZIP into your AddOns folder. Enable ! " .. title .. " in ESO and reload the UI."
        end
    elseif addon.enabled == false then
        status = "Installed, disabled."
        guidance = "Enable " .. title .. " in ESO's Add-Ons menu and reload the UI."
    elseif addon.state and ADDON_STATE_ENABLED and addon.state ~= ADDON_STATE_ENABLED then
        status = "Installed, needs attention."
        guidance = "Check " .. title .. " in ESO's Add-Ons menu for compatibility or dependency messages, then reload the UI."
    elseif addon.openStandalone then
        status = "Standalone settings available."
        guidance = "This version exposes its settings in a standalone panel."
        openStandalone = addon.openStandalone
    elseif addon.settingsLocation then
        status = "Uses ESO settings."
        guidance = addon.settingsLocation
    else
        status = "Installed."
        guidance = "This add-on has no settings available to display in the themed menu."
    end
    category.status = status
    controls[#controls + 1] = {type = "description", text = guidance}
    if openStandalone then
        controls[#controls + 1] = {type = "button", name = "Open standalone settings",
            tooltip = "Open this add-on's own settings panel for the version already installed.", func = openStandalone}
    end
    if RequestOpenUnsafeURL and addon.bundled then
        controls[#controls + 1] = {type = "button", name = "Open add-on downloads",
            tooltip = "Open the ESO Beast release page to get the installer or a separate add-on ZIP.", func = function()
            RequestOpenUnsafeURL("https://github.com/Geurtsy/GeurtsESOBeastUI/releases/latest")
        end}
    end
    return category
end

function playerLayout:RegisterSettingsWindow(menu, quickSettings, features, advancedGroups)
    local name = "|c62FFA6Geurts|r ESO Beast"
    local id = KEYBOARD_OPTIONS.currentPanelId
    KEYBOARD_OPTIONS.currentPanelId = id + 1
    KEYBOARD_OPTIONS.panelNames[id] = name
    KEYBOARD_OPTIONS.controlTable[id] = {}
    self.settingsMenuId = id

    local fragment, activeCategory
    local advanced = {name = "Advanced", controls = {}}
    local function RefreshControls(changed)
        local panel = activeCategory and activeCategory.panel
        if not panel or menu.util.GetTopPanel(changed) ~= panel then return end
        for _, control in ipairs(panel.controlsToRefresh) do
            if control ~= changed then
                if control.data and control.data.refreshChoices then
                    control:UpdateChoices(control.data.choices, control.data.choicesValues)
                end
                if control.UpdateValue then control:UpdateValue() end
            end
            if control.UpdateDisabled then control:UpdateDisabled() end
            if control.UpdateWarning then control:UpdateWarning() end
        end
    end
    local function CreateHeading(parent, text, width, category)
        local height = category and 34 or 25
        local heading = Control(parent, CT_CONTROL, width, height, 0, 0)
        local edge = {0.025, 0.09, 0.06, 0.25}
        local center = category and {0.10, 0.31, 0.21, 0.92} or {0.075, 0.22, 0.15, 0.83}
        for side = 0, 1 do
            local background = Control(heading, CT_TEXTURE, width / 2, height, side * width / 2, 0)
            matrix.SampleWhite(background)
            background:SetDrawLayer(DL_BACKGROUND)
            local start, finish = edge, center
            if side == 1 then start, finish = finish, start end
            background:SetGradientColors(ORIENTATION_HORIZONTAL,
                start[1], start[2], start[3], start[4], finish[1], finish[2], finish[3], finish[4])
        end
        local label = Label(heading, width - 16, height, 8, 0, category and 17 or 13,
            COLORS.text, TEXT_ALIGN_CENTER, true, true)
        label:SetText(text:upper())
        label:SetDrawLayer(DL_TEXT)
        return heading
    end
    local function AnchorSetting(control, previous)
        if previous then
            control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 12)
        else
            control:SetAnchor(TOPLEFT)
        end
    end

    local function AddControls(panel, options)
        local previous
        for _, option in ipairs(options) do
            local control
            if option.type == "header" then
                control = CreateHeading(panel.scroll, option.name, panel:GetWidth() - 60, false)
            else
                control = LAMCreateControl[option.type](panel, option)
                if option.type == "button" and control.button then
                    local button = control.button
                    local buttonWidth, buttonHeight = button:GetDimensions()
                    button:SetDimensions(option.icon and buttonWidth + 6 or buttonWidth * 1.2, buttonHeight + 6)
                    control:SetHeight(math.max(control:GetHeight() + 6, buttonHeight + 6))
                    button:SetClickSound(HUD_CLICK_SOUND)
                end
            end
            AnchorSetting(control, previous)
            previous = control
        end
    end
    local function CreateWindow()
        local width, height = 888, 830
        local inset, sidebarWidth, contentX, contentY = 24, 208, 258, 76
        local window = WM:CreateTopLevelWindow(ADDON .. "SettingsWindow")
        window:SetDimensions(width, height)
        window:SetHidden(true)
        ZO_ReanchorControlForLeftSidePanel(window)
        local background = Backdrop(window, width, height, 0, 0, COLORS.panel, COLORS.border)
        matrix.RoundPanel(background)

        local title = Label(window, contentX - 2 * inset, 40, inset, 20, 24, COLORS.text, nil, true)
        title:SetText(name)
        local rule = matrix.Solid(window, DL_BACKGROUND, 0.20, 0.50, 0.33, 0.85)
        rule:SetDimensions(width - 2 * inset, 1)
        rule:SetAnchor(TOPLEFT, window, TOPLEFT, inset, 61)
        local divider = matrix.Solid(window, DL_BACKGROUND, 0.14, 0.31, 0.22, 0.85)
        divider:SetDimensions(1, height - contentY - inset)
        divider:SetAnchor(TOPLEFT, window, TOPLEFT, sidebarWidth + inset + 12, contentY)

        local function CreatePanel(category)
            local panel = LAMCreateControl.panel(window, {
                type = "panel", name = category.name, registerForRefresh = true,
            })
            panel:SetDimensions(width - contentX - inset, height - contentY - inset)
            panel:SetAnchor(TOPLEFT, window, TOPLEFT, contentX, contentY)
            panel.label:SetHidden(true)
            local heading = CreateHeading(panel, category.name, panel:GetWidth() - 60, true)
            panel.container:ClearAnchors()
            panel.container:SetAnchor(TOPLEFT, heading, BOTTOMLEFT, 0, 16)
            panel.container:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -3, -3)
            category.panel = panel
            AddControls(panel, category.controls)
            return panel
        end

        local function SetSidebarSelected(category, selected)
            local nav = category.nav or category
            if nav.highlight then
                nav.highlight:SetHidden(not selected)
                SetThemedColor(nav.label, selected and COLORS.text or COLORS.muted)
            end
        end

        local function SelectCategory(category)
            if activeCategory == category then return end
            if activeCategory then
                activeCategory.panel:SetHidden(true)
                SetSidebarSelected(activeCategory, false)
            end
            local panel = category.panel or CreatePanel(category)
            activeCategory = category
            SetSidebarSelected(category, true)
            panel:SetHidden(false)
            RefreshControls(panel)
        end

        local addons = {name = "Add-ons", controls = {
            {type = "button", name = DISPLAY_NAME,
                tooltip = "Open Quick Settings for the main ESO Beast HUD.",
                func = function() SelectCategory(quickSettings) end},
        }}
        table.insert(features, 1, addons)
        for index, addon in ipairs(self:ReadCompanionAddons()) do
            local category, advancedSettings = self:BuildCompanionSettings(addon)
            table.insert(features, index + 1, category)
            if advancedSettings then advancedGroups[#advancedGroups + 1] = advancedSettings end
            addons.controls[#addons.controls + 1] = {
                type = "button", name = addon.title,
                tooltip = category.status .. " Open the " .. category.name .. " page.",
                func = function() SelectCategory(category) end,
            }
        end

        local search = WM:CreateControlFromVirtual(ADDON .. "SettingsSearch", window, "ZO_DefaultEdit")
        local clearWidth = 92
        local searchWidth = width - contentX - inset - clearWidth - 12
        local searchBackdrop = Backdrop(window, searchWidth, 32, contentX, 23, COLORS.panel, COLORS.border)
        search:SetAnchor(LEFT, searchBackdrop, LEFT, 9, 0)
        search:SetDimensions(searchWidth - 18, 30)
        search:SetFont("ZoFontEdit20NoShadow")
        search:SetDefaultText("Search ESO Beast settings")

        local results = {name = "Search results", controls = {}}
        local previousCategory, emptyLabel
        local entries, indexed = {}, {}
        local function IndexSettings(category, prefix)
            local heading = prefix .. category.name
            for _, option in ipairs(category.controls) do
                local key = option.settingKey or option
                if option.getFunc and option.setFunc and type(option.name) == "string" and not indexed[key] then
                    local tooltip = menu.util.GetStringFromValue(option.tooltip)
                    local text = heading .. " " .. option.name .. " " .. (tooltip or "")
                    entries[#entries + 1] = {option = option, heading = heading, text = zo_strlower(text)}
                    indexed[key] = true
                end
            end
        end
        for _, category in ipairs(features) do IndexSettings(category, "") end
        for _, group in ipairs(advancedGroups) do IndexSettings(group, "Advanced / ") end
        IndexSettings(quickSettings, "")

        local clear
        local function ClearSearch()
            search:SetText("", true)
            clear:SetHidden(true)
            search:LoseFocus()
            if activeCategory == results then SelectCategory(previousCategory or quickSettings) end
        end
        local clearLabel
        clear, clearLabel = CreateHudButton(window, clearWidth, 38, width - inset - clearWidth, 20, ClearSearch, {rounded = true})
        clearLabel:SetText("Clear")
        clear:SetHidden(true)

        local function MatchAllWords(text, words)
            for _, word in ipairs(words) do
                local start = text:find(word, 1, true)
                if #word <= 2 then
                    while start and start > 1 and text:sub(start - 1, start - 1):match("%w") do
                        start = text:find(word, start + 1, true)
                    end
                end
                if not start then return false end
            end
            return true
        end

        local headings = {}
        search:SetHandler("OnTextChanged", function()
            local words = {}
            local query = zo_strlower(search:GetText()):match("^%s*(.-)%s*$")
            for word in query:gmatch("%S+") do words[#words + 1] = word end
            clear:SetHidden(query == "")
            if query == "" then
                if activeCategory == results then SelectCategory(previousCategory or quickSettings) end
                return
            end
            if activeCategory ~= results then previousCategory = activeCategory end
            SelectCategory(results)
            local panel, previous, lastHeading = results.panel
            for _, heading in pairs(headings) do heading:SetHidden(true) end
            for _, entry in ipairs(entries) do
                if #query >= 2 and MatchAllWords(entry.text, words) then
                    if entry.heading ~= lastHeading then
                        lastHeading = entry.heading
                        local heading = headings[lastHeading]
                        if not heading then
                            heading = CreateHeading(panel.scroll, lastHeading, panel:GetWidth() - 60, false)
                            headings[lastHeading] = heading
                        end
                        heading:ClearAnchors()
                        AnchorSetting(heading, previous)
                        heading:SetHidden(false)
                        previous = heading
                    end
                    local control = entry.control
                    if not control then
                        local option = {}
                        for key, value in pairs(entry.option) do option[key] = value end
                        option.reference = nil
                        control = LAMCreateControl[option.type](panel, option)
                        entry.control = control
                    end
                    control:ClearAnchors()
                    AnchorSetting(control, previous)
                    control:SetHidden(false)
                    previous = control
                elseif entry.control then
                    entry.control:SetHidden(true)
                end
            end
            if not emptyLabel then
                emptyLabel = Label(panel.scroll, panel:GetWidth() - 60, 28, 0, 0, 15, COLORS.muted, nil, true)
            end
            emptyLabel:SetText(#query < 2 and "Type at least two characters." or "No matching settings.")
            emptyLabel:SetHidden(previous ~= nil)
            local scrollBar = panel.container:GetNamedChild("ScrollBar")
            if scrollBar and scrollBar.SetValue then scrollBar:SetValue(0) end
            RefreshControls(panel)
        end)
        search:SetHandler("OnEscape", ClearSearch)

        for _, group in ipairs(advancedGroups) do
            group.nav = advanced
            table.insert(group.controls, 1, {
                type = "button", name = "Back to Advanced",
                tooltip = "Return to the list of advanced settings categories.",
                func = function() SelectCategory(advanced) end,
            })
            advanced.controls[#advanced.controls + 1] = {
                type = "button", name = group.name,
                tooltip = "Open detailed settings for " .. group.name .. ".",
                func = function() SelectCategory(group) end,
            }
        end

        local navigation = WM:CreateControlFromVirtual(ADDON .. "SettingsNavigation", window, "ZO_ScrollContainer")
        navigation:SetDimensions(sidebarWidth + 12, height - contentY - inset)
        navigation:SetAnchor(TOPLEFT, window, TOPLEFT, inset, contentY)
        ZO_Scroll_SetUseFadeGradient(navigation, false)
        local navigationContents = navigation:GetNamedChild("ScrollChild")
        navigationContents:SetResizeToFitPadding(0, 8)
        local sidebarButtonHeight, sidebarStep = 38, 44
        local function AddSidebarButton(category, y)
            local button = Control(navigationContents, CT_BUTTON, sidebarWidth - 4, sidebarButtonHeight, 0, y)
            button:SetMouseEnabled(true)
            button:SetClickSound(HUD_CLICK_SOUND)
            button:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
            matrix.AddButtonHover(button)
            category.highlight = matrix.Solid(button, DL_BACKGROUND, 0.08, 0.24, 0.15, 0.98)
            category.highlight:SetAnchorFill(button)
            category.highlight:SetHidden(true)
            local accent = matrix.Solid(category.highlight, DL_CONTROLS, 0.38, 1, 0.65, 1)
            accent:SetDimensions(2, sidebarButtonHeight - 6)
            accent:SetAnchor(LEFT, category.highlight, LEFT, 0, 0)
            category.label = Label(button, sidebarWidth - 18, sidebarButtonHeight, 13, 0, 15, COLORS.muted, nil, true)
            category.label:SetText(category.name)
            category.label:SetMouseEnabled(false)
            button:SetHandler("OnClicked", function(_, mouseButton)
                if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
                if activeCategory == results then ClearSearch() end
                SelectCategory(category)
            end)
        end
        AddSidebarButton(quickSettings, 0)
        local quickDivider = matrix.Solid(navigationContents, DL_BACKGROUND, 0.20, 0.50, 0.33, 0.85)
        quickDivider:SetDimensions(sidebarWidth - 24, 1)
        quickDivider:SetAnchor(TOPLEFT, navigationContents, TOPLEFT, 8, 46)
        local featureLabel = Label(navigationContents, sidebarWidth - 16, 20, 8, 56, 12, COLORS.muted, nil, true)
        featureLabel:SetText("FEATURES")
        for index, category in ipairs(features) do
            AddSidebarButton(category, 80 + (index - 1) * sidebarStep)
        end
        local advancedY = 80 + #features * sidebarStep + 12
        local advancedDivider = matrix.Solid(navigationContents, DL_BACKGROUND, 0.20, 0.50, 0.33, 0.85)
        advancedDivider:SetDimensions(sidebarWidth - 24, 1)
        advancedDivider:SetAnchor(TOPLEFT, navigationContents, TOPLEFT, 8, advancedY - 9)
        AddSidebarButton(advanced, advancedY)
        CALLBACK_MANAGER:RegisterCallback("LAM-RefreshPanel", RefreshControls)
        SelectCategory(quickSettings)
        fragment = ZO_FadeSceneFragment:New(window, true, 100)
    end

    ZO_GameMenu_AddSettingPanel({
        id = id,
        name = name,
        longname = name,
        callback = function()
            if not fragment then CreateWindow() end
            KEYBOARD_OPTIONS:ChangePanels(id)
            SCENE_MANAGER:AddFragment(fragment)
            RefreshControls(activeCategory.panel)
        end,
        unselectedCallback = function()
            if fragment then SCENE_MANAGER:RemoveFragment(fragment) end
        end,
    })
end

local function RegisterSettings()
    local menu = LibAddonMenu2
    if not menu then return end

    local function Checkbox(name, key, tooltip, default, disabled)
        if default == nil then default = DEFAULTS[key] end
        return { type = "checkbox", name = name, tooltip = tooltip, default = default, disabled = disabled, settingKey = key,
            getFunc = function() return settings[key] end,
            setFunc = function(value) SetOption(key, value) end }
    end
    local function ModeLocksLayout() return playerLayout:IsMode() end
    local function Slider(name, key, minimum, maximum, tooltip, step, decimals, disabled)
        return { type = "slider", name = name, min = minimum, max = maximum, step = step or 1, decimals = decimals, settingKey = key,
            tooltip = tooltip, default = DEFAULTS[key], disabled = disabled,
            getFunc = function() return settings[key] end,
            setFunc = function(value) SetOption(key, value) end }
    end
    local function GamePanelSlider(name, key, minimum, maximum, tooltip, step)
        local slider = Slider(name, key, minimum, maximum, tooltip, step)
        slider.getFunc = function()
            return playerLayout.editor:ProfileValue(playerLayout.mode.target == 1, key)
        end
        slider.setFunc = function(value)
            local combat, editor = playerLayout.mode.target == 1, playerLayout.editor
            editor:SetProfileValue(combat, key, value)
            if key == "geurtsyAbilityAttributeWidthPercent" then
                if combat then
                    editor:SetProfileValue(true, "abilityWidth", value)
                    editor:SetProfileValue(true, "attributeWidth", value)
                    editor:SetProfileValue(true, "abilityRowWidth", nil)
                    editor:SetProfileValue(true, "attributeRowWidth", nil)
                else
                    editor:SetProfileValue(false, "explorationRowWidth", nil)
                end
            elseif combat and key == "geurtsyAbilityAttributeHeightPercent" then
                editor:SetProfileValue(true, "abilityHeight", value)
                editor:SetProfileValue(true, "attributeHeight", value)
            elseif key == "geurtsyQuickslotWidthPercent" then
                editor:SetProfileValue(combat, "quickslotWidth", nil)
            elseif key == "geurtsyQuickslotHeightPercent" then
                editor:SetProfileValue(combat, "quickslotHeight", nil)
            elseif key == "geurtsyBuffWidthPercent" then
                editor:SetProfileValue(combat, "buffWidth", nil)
            end
            ApplySettings()
        end
        return slider
    end
    local function ColorPicker(name, key, tooltip, disabled)
        return {
            type = "colorpicker", name = name, tooltip = tooltip, default = DEFAULTS[key], disabled = disabled, settingKey = key,
            getFunc = function()
                local color = settings[key]
                return color.r, color.g, color.b
            end,
            setFunc = function(red, green, blue)
                -- The section reset passes the default table. The colour picker passes three channels.
                if type(red) == "table" then red, green, blue = red.r, red.g, red.b end
                SetOption(key, {r = red, g = green, b = blue})
            end,
        }
    end
    local enabled = Checkbox("Enable Geurts ESO Beast UI", "enabled",
        "Turn the ESO Beast HUD on or off. Your layout and preferences are kept.")
    local scale = Slider("HUD scale (%)", "scale", 65, 115,
        "Resize the regular HUD as a whole. Geurtsy Mode has its own scale.")
    local opacity = Slider("HUD opacity (%)", "opacity", 35, 100,
        "Set how transparent the HUD panels and their contents appear.")
    local spacing = Slider("Panel spacing", "playerSectionGap", 4, 48,
        "Sets the minimum gap between visible HUD panels and sections.")
    spacing.disabled = ModeLocksLayout
    local interaction = {
        type = "dropdown", name = "Interaction panel", default = DEFAULTS.interactionPlacement,
        choices = {"Off", "Replace ability bars", "Replace attributes bar", "Near the crosshair"},
        choicesValues = {"off", "abilities", "attributes", "standalone"},
        tooltip = "Choose where interaction prompts appear on the player HUD. The full-screen death recap handles respawn prompts when enabled.",
        getFunc = function() return settings.interactionPlacement end,
        setFunc = function(value) SetOption("interactionPlacement", value) end,
    }
    local cursorKey = Checkbox("Show Cursor Key", "showCursorHotkey",
        "Show the cursor hotkey and binding controls above the player buffs.")
    local quickSettings = {name = "Quick Settings", controls = {
        enabled,
        Checkbox("Geurtsy Mode", "geurtsyMode",
            "Anchor the HUD and switch smoothly between exploration and combat. Turn this off to edit panel positions."),
        Slider("Geurtsy Mode scale (%)", "geurtsyScale", 65, 125,
            "Resize the Geurtsy Mode HUD and its minimap stack. At 100%, it uses your usual panel sizes."),
        scale, opacity,
        Checkbox("Lock HUD layout", "lockHudLayout",
            "Prevent accidental panel moves and resizes. QuickSlot assignments use their own drag setting."),
        Checkbox("Prevent panel overlap", "autoArrangeHud",
            "Keep HUD panels apart when the layout changes or you drag a panel."),
        { type = "header", name = "Show on HUD" },
        interaction, cursorKey,
        Checkbox("Player attributes", "showAttributes",
            "Show the Health, Magicka and Stamina panel and any enabled secondary meters."),
        Checkbox("Player buffs", "showBuffs",
            "Show your player effect icons and use the filters in Player Buffs to choose which effects appear."),
        Checkbox("Ability bars", "showSkills",
            "Show the custom weapon ability bars. Geurtsy Mode keeps its ability bars visible."),
        Checkbox("Potions and quickslots", "showQuickslots",
            "Show the QuickSlot wheel shortcuts and the selected QuickSlot. Each has its own visibility switch."),
        Checkbox("Party frames", "showGroup", "Show cards for your party members. Your companion has a separate switch."),
        Checkbox("Companion frame", "showCompanion", "Show your companion's card independently of the party.", true),
        Checkbox("Upkeep panel", "showIndicators",
            "Show food status, equipment condition, storage capacity and the enabled shortcuts."),
        Checkbox("Target information", "showTargetInfo",
            "Show the Target Info panel. It moves to the top in combat."),
        Checkbox("FPS and Ping monitor", "showPerformanceMonitor", "Show the FPS and Ping monitor on the HUD."),
        Checkbox("Quest tracker", "showQuestTracker", "Show journal quests and quest actions on the HUD."),
        Checkbox("Loot Log panel", "showLootLog",
            "Show the reward history panel. Recording can continue while the panel is hidden."),
    }}
    local nativeUI = {name = "Native ESO UI", controls = {
        Checkbox("Hide ESO resource bars", "hideDefaultAttributes",
            "Hide ESO's Health, Magicka and Stamina bars while ESO Beast shows them. Applies to mount stamina when its ESO Beast meter is enabled."),
        Checkbox("Hide ESO player buffs and debuffs", "hideDefaultBuffs",
            "Hide the player effect icons while ESO Beast shows player buffs and debuffs."),
        Checkbox("Hide ESO ability slots", "hideDefaultSkills",
            "Hide ESO's weapon ability slots while the ESO Beast ability bars are enabled."),
        Checkbox("Hide ESO quickslot", "hideDefaultQuickslot",
            "Hide ESO's active quickslot button while the ESO Beast quickslot display is enabled."),
        Checkbox("Hide ESO's FPS and Ping meters", "hideDefaultPerformanceMeter",
            "Hide the native meters while ESO Beast's performance monitor is visible."),
        Checkbox("Hide ESO target frame", "hideDefaultTargetFrame",
            "Hide ESO's target frame while Target Info shows the current target."),
        Checkbox("Hide ESO group frames", "hideDefaultGroup",
            "Hide ESO's party member frames while ESO Beast shows the party."),
        Checkbox("Hide ESO companion frame", "hideDefaultCompanion",
            "Hide your companion's ESO frame while ESO Beast shows its companion card."),
        Checkbox("Hide ESO quest tracker", "hideStockQuestTracker",
            "Hide ESO's tracker while the Geurts tracker is enabled and there are quests in the journal."),
        Checkbox("Replace ESO compass frame", "replaceDefaultCompass",
            "Use the Matrix compass frame and bearing display when the Matrix theme is selected."),
    }}
    local function ResetLootLayout()
        local panels = playerLayout.panels
        panels:ResetTarget(panels.targets[playerLayout.lootLog.panel])
    end
    local combatChoices, combatValues = {"Always", "In combat only", "Out of combat only"}, {"always", "combat", "peace"}
    local function CombatVisibility(name, key, tooltip)
        return {
            type = "dropdown", name = name, settingKey = key, tooltip = tooltip,
            choices = combatChoices, choicesValues = combatValues, default = DEFAULTS[key],
            getFunc = function() return settings[key] end,
            setFunc = function(value) SetOption(key, value) end,
        }
    end
    local combatDisplay = {name = "Combat Display", controls = {
        CombatVisibility("Loot Log visibility", "lootCombatVisibility",
            "Choose when the Loot Log is visible outside Geurtsy Mode. Geurtsy Mode fades it out in combat. Rewards can still be recorded while hidden."),
        CombatVisibility("Quest Tracker visibility", "questCombatVisibility",
            "Choose when the custom tracker is visible. Quest map filters and Native ESO UI preferences still apply."),
        CombatVisibility("Upkeep panel visibility", "upkeepCombatVisibility",
            "Choose when to show Upkeep outside Geurtsy Mode. Geurtsy Mode fades it out in combat."),
        CombatVisibility("Player buff visibility", "buffsCombatVisibility",
            "Choose when to show the player effect bar outside Geurtsy Mode."),
        CombatVisibility("QuickSlot bar visibility", "quickslotsCombatVisibility",
            "Choose when the bar is visible. QuickSlot keybindings still work when the bar is hidden."),
        CombatVisibility("Cursor Key visibility", "cursorCombatVisibility",
            "Choose when to show the Cursor Key widget. Your keybinding still works while it is hidden."),
    }}
    local hotkeys = {name = "Hotkeys", controls = {
        {type = "description", text = "Select a key button to assign a shortcut. Existing QuickSlot bindings are in ESO's Controls menu."},
    }}
    for _, shortcut in ipairs(playerLayout.hotkeys) do
        local actionName = shortcut.action or ("GEURTS_WOODLAND_" .. shortcut.id)
        hotkeys.controls[#hotkeys.controls + 1] = {
            type = "custom", minHeight = 36, maxHeight = 36, tooltip = shortcut.tooltip,
            createFunc = function(control)
                local width = control:GetWidth()
                local label = Label(control, width - 179, 36, 0, 0, 15, COLORS.text, nil, true, true)
                label:SetText(shortcut.name)
                local button, valueLabel = CreateHudButton(control, 168, 34, width - 168, 0, function()
                    local layer, category, action = GetActionIndicesFromName(actionName)
                    if not layer then return end
                    ZO_Dialogs_ShowDialog("BINDINGS", {
                        layerIndex = layer, categoryIndex = category, actionIndex = action, bindingIndex = 1,
                        localizedActionName = shortcut.name,
                    })
                end, {rounded = true})
                label:SetMouseEnabled(true)
                for _, target in ipairs({label, button}) do
                    target:SetHandler("OnMouseEnter", function(hovered)
                        ZO_Tooltips_ShowTextTooltip(hovered, BOTTOM, shortcut.tooltip)
                    end, "GeurtsSettingsTooltip")
                    target:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip, "GeurtsSettingsTooltip")
                    target:SetHandler("OnEffectivelyHidden", ZO_Tooltips_HideTextTooltip, "GeurtsSettingsTooltip")
                end
                local function RefreshBinding()
                    local available = shortcut.id ~= "MINIMAP" or GeurtsESOBeastMinimap_ToggleVisibility ~= nil
                    button:SetEnabled(available)
                    local binding = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(actionName)
                    local text = binding and binding ~= "" and binding or "Unbound"
                    valueLabel:SetText(available and text or "Minimap disabled")
                end
                playerLayout.refreshHotkeyLabels = playerLayout.refreshHotkeyLabels or {}
                playerLayout.refreshHotkeyLabels[actionName] = RefreshBinding
                RefreshBinding()
            end,
        }
    end
    local function UpkeepReadoutDisabled(key)
        return function() return not settings.showIndicators or not settings[key] end
    end
    local function SettingsChoice(name, key, choices, values, tooltip, disabled)
        return {
            type = "dropdown", name = name, settingKey = key, default = DEFAULTS[key],
            choices = choices, choicesValues = values, tooltip = tooltip, disabled = disabled,
            getFunc = function() return settings[key] end,
            setFunc = function(value) SetOption(key, value) end,
        }
    end
    local pickerChoices, pickerValues = hud.quickslotPicker.FilterChoices()
    local lootChoices, lootValues = playerLayout.lootLog.HistoryChoices()
    local function CombatCardsDisabled() return not settings.showCombatChatCards end
    local features = {
        combatDisplay, hotkeys, nativeUI,
        { name = "Game Panel", controls = {
            GamePanelSlider("Abilities and Attributes height (%)", "geurtsyAbilityAttributeHeightPercent", 50, 150,
                "Sets the shared height of the Ability Bar and Attributes Panel in Geurtsy Mode.", 5),
            GamePanelSlider("Abilities and Attributes width (%)", "geurtsyAbilityAttributeWidthPercent", 50, 150,
                "Sets the shared width of the Ability Bar and Attributes Panel in Geurtsy Mode.", 5),
            GamePanelSlider("Quick Slot Bar height (%)", "geurtsyQuickslotHeightPercent", 50, 200,
                "Sets the Quick Slot Bar height in Geurtsy Mode. It stays shorter than Abilities and Attributes.", 5),
            GamePanelSlider("Quick Slot Bar width (%)", "geurtsyQuickslotWidthPercent", 50, 150,
                "Sets the Quick Slot Bar width in Geurtsy Mode. It stays narrower than Abilities and Attributes.", 5),
            GamePanelSlider("Buff Bar height (%)", "geurtsyBuffHeightPercent", 50, 150,
                "Changes the height of player buff icons in Geurtsy Mode. Icons stay within the Game Panel width.", 5),
            GamePanelSlider("Buff Bar width (%)", "geurtsyBuffWidthPercent", 50, 150,
                "Spreads player buffs across a wider or narrower row. Icons stay square and resize if needed to fit.", 5),
        } },
        { name = "Player Attributes", controls = {
            Checkbox("Player attributes", "showAttributes", "Magicka, Health, Stamina, and their secondary meters."),
            { type = "header", name = "Resource values" },
            Checkbox("Maximum attribute values", "attributeMax",
                "Show the maximum value alongside each current resource value."),
            Checkbox("Attribute percentages", "attributePercent",
                "Show each resource as a percentage of its maximum."),
            { type = "header", name = "Secondary meters" },
            Checkbox("Player shield bar", "showPlayerShield", "Show the absorption shield meter when you have a shield."),
            Checkbox("XP bar", "showXP",
                "Show the experience or Champion Point progress meter."),
            Checkbox("Mount stamina bar", "showMountStamina", "Show your mount's stamina meter while mounted."),
            { type = "header", name = "Low health" },
            Checkbox("Player low health alerts", "playerHealthAlerts", "Show a Warning Panel alert when Health is low. The standard HUD also pulses the player attributes."),
            Slider("Player low health threshold (%)", "playerHealthAlertThreshold", 1, 100,
                "Show a low health warning below this percentage."),
            { type = "header", name = "Low Magicka and Stamina" },
            Checkbox("Player low Magicka alerts", "playerMagickaAlerts", "Show a Warning Panel alert when Magicka is low. The standard HUD also pulses the player attributes in blue."),
            Slider("Player low Magicka threshold (%)", "playerMagickaAlertThreshold", 1, 100,
                "Show a low Magicka warning below this percentage."),
            Checkbox("Player low Stamina alerts", "playerStaminaAlerts", "Show a Warning Panel alert when Stamina is low. The standard HUD also pulses the player attributes in purple."),
            Slider("Player low Stamina threshold (%)", "playerStaminaAlertThreshold", 1, 100,
                "Show a low Stamina warning below this percentage."),
            {
                type = "button", name = "Preview player alert", reference = PLAYER_ALERT_PREVIEW_BUTTON,
                tooltip = "Watch a sample attribute panel drop below the chosen health threshold.",
                disabled = function() return not settings.playerHealthAlerts end,
                func = TogglePlayerAlertPreview,
            },
            { type = "custom", minHeight = 0, maxHeight = 250, createFunc = CreatePlayerAlertPreview },
        } },
        { name = "Player Buffs", controls = {
            Checkbox("Character name", "showPlayerName", "Show your character's name near the player HUD."),
            Checkbox("Player effect bar", "showBuffs",
                "Show your player effect icons and use the filters in Player Buffs to choose which effects appear."),
            { type = "header", name = "Effects on screen" },
            Checkbox("Beneficial effects", "showPlayerBeneficialBuffs",
                "Include helpful effects in the player buff bar. Permanent and long-duration buffs also have their own filters."),
            Checkbox("Debuffs", "showPlayerDebuffs", "Show harmful effects with red borders."),
            Checkbox("Permanent effects", "showPermanentBuffs", "Include effects without an expiry timer, such as Mundus boons."),
            Checkbox("Recall cooldown", "showRecallBuff", "Show when your wayshrine recall cost will return to normal."),
            SettingsChoice("Player effect order", "playerBuffOrder",
                {"Debuffs and utility first", "Soonest expiry first", "Name A–Z"}, {"priority", "expiry", "name"},
                "Change the order of player effects without changing which effects are included."),
            { type = "header", name = "Effect readouts" },
            Checkbox("Buff countdowns", "showBuffTimers",
                "Show the time left on timed player effects. Permanent effects have no countdown."),
            Checkbox("Buff stack counts", "showBuffStacks",
                "Show a stack number on effects that can accumulate."),
            Checkbox("Buff hover tooltips", "buffTooltips",
                "Hover a player effect to read its name and available effect details."),
        } },
        { name = "Ability Bars", controls = {
            Checkbox("Ability bars", "showSkills",
                "Show the custom weapon ability bars. Geurtsy Mode keeps its ability bars visible."),
            CombatVisibility("Ability bar visibility", "skillCombatVisibility",
                "Choose when the custom ability bars appear. Geurtsy Mode keeps its ability bars visible."),
            { type = "header", name = "Bars and keys" },
            Checkbox("Show both skill bars", "bothSkills",
                "Show the inactive weapon bar as well as the active bar outside Geurtsy Mode."),
            Checkbox("Ability hotkeys", "showSkillHotkeys", "Show the assigned keys below ability icons."),
            Checkbox("Back bar hotkeys", "showBackBarHotkeys",
                "Show the bindings on the inactive weapon bar when ability hotkeys are enabled."),
            { type = "header", name = "Effect timers" },
            Checkbox("Ability duration countdowns", "showSkillDurations", "Shows seconds remaining on each active ability effect."),
            Checkbox("Ability duration bars", "showSkillDurationBars", "Shows a vertical bar for time remaining on an active ability effect."),
            Slider("Warn before an ability effect ends (seconds)", "skillDurationWarningSeconds", 0, 20,
                "Highlight visible duration counters and bars as an effect expires. Zero disables the highlight.",
                nil, nil, function() return not (settings.showSkillDurations or settings.showSkillDurationBars) end),
            { type = "header", name = "Expiry feedback" },
            Checkbox("Animate ability tiles", "animateSkillTiles", "Shrink active tiles and briefly grow them when an effect ends."),
            Checkbox("Floating ability expiry alerts", "showSkillExpiryAlerts",
                "Show an alert when a timed ability effect ends, even if its weapon bar is hidden."),
            SettingsChoice("Weapon bars to alert for", "skillExpiryAlertScope",
                {"Both weapon bars", "Active weapon bar only", "Inactive weapon bar only"}, {"both", "active", "inactive"},
                "Uses the casting bar's active or inactive status when the effect expires.",
                function() return not settings.showSkillExpiryAlerts end),
            {
                type = "button", name = "Preview duration bar", reference = skillMotion.previewButton,
                tooltip = "Watch your duration countdown, expiry warning and tile animation settings on a sample ability.",
                func = ToggleSkillPreview,
            },
            { type = "custom", minHeight = 0, maxHeight = 80, createFunc = CreateSkillPreview },
            Checkbox("Ability cooldown counters", "showSkillCooldowns", "Show the time until an ability can be used again."),
            Checkbox("Ability hover tooltips", "skillTooltips",
                "Hover a slotted ability to read its tooltip."),
        } },
        { name = "Interaction & Cursor", controls = {
            interaction,
            Checkbox("World interaction prompts", "showWorldInteractionPrompt",
                "Show the HUD prompt for objects and NPCs. When off, ESO shows its own prompt."),
            Checkbox("Player interaction prompts", "showPlayerInteractionPrompt",
                "Show the HUD prompt when targeting another player. When off, ESO handles the prompt and menu."),
            { type = "button", name = "Reset interaction panel position",
                tooltip = "Restore the custom interaction panel's default location.", disabled = ModeLocksLayout,
                func = function() SetOption("interactionPosition", nil) end },
            { type = "header", name = "Travel" },
            Checkbox("Wayshrine quest picker", "showWayshrineQuestPicker",
                "Offer quest destinations when you activate a wayshrine. When off, the normal map opens."),
            Checkbox("HUD travel confirmation", "showCustomTravelConfirmation",
                "Use the HUD-styled travel confirmation when the interaction panel and ability bars are enabled."),
            { type = "header", name = "Cursor" },
            cursorKey,
            { type = "button", name = "Reset Cursor Key position",
                tooltip = "Restore the Cursor Key widget to its default location.", disabled = ModeLocksLayout,
                func = function() SetOption("cursorKeyPosition", nil) end },
        } },
        { name = "Death Recap", controls = {
            Checkbox("Full-screen death recap", "showDeathRecap",
                "Show combat stats, respawn actions, and revive offers. Use ESO's death recap key to hide or reopen the screen."),
            Checkbox("Open the recap automatically on death", "deathRecapOpenAutomatically",
                "Turn off to open the recap manually using ESO's death recap key or button."),
            Slider("Combat history to show (seconds)", "deathRecapLookbackSeconds",
                hud.deathRecap.minimumLookbackSeconds, hud.deathRecap.maximumLookbackSeconds,
                    "Choose how far back the recap looks before your defeat."),
            SettingsChoice("Combat events to show", "deathRecapEventFilter",
                {"All events", "Damage taken", "Healing and absorption"}, {"all", "damage", "recovery"},
                "Filter the combat event list. The summary totals still cover the full time range."),
            Checkbox("Show equipment damage", "deathRecapShowEquipment",
                "Include equipment condition and repair information in the Death Recap."),
            Checkbox("Show Soul Gem preference buttons", "deathRecapShowSoulGems",
                "Hide these buttons to use your normal Soul Gem preference when reviving."),
        } },
        { name = "QuickSlots & Potions", controls = {
            Checkbox("Potions and quickslots", "showQuickslots",
                "Show the QuickSlot wheel shortcuts and the selected QuickSlot. Each has its own visibility switch."),
            { type = "header", name = "Slots on screen" },
            Checkbox("QuickSlot wheel shortcuts", "showQuickslotWheel",
                "Show the QuickSlot slots you can select from the HUD, including empty slots."),
            Checkbox("Selected potion or QuickSlot", "showActiveQuickslot",
                "Show the item or action currently selected for the QuickSlot key."),
            Checkbox("QuickSlot hotkeys", "showQuickslotHotkeys", "Show bindings on the QuickSlot wheel shortcuts."),
            Checkbox("QuickSlot item counts", "showQuickslotCount",
                "Show the remaining quantity of slotted consumables."),
            Checkbox("QuickSlot cooldowns", "showQuickslotCooldowns",
                "Show the time before a QuickSlotted item can be used again."),
            Checkbox("QuickSlot hover tooltips", "quickslotTooltips",
                "Hover a filled QuickSlot to see the assigned item or action."),
            Slider("Low QuickSlot item count", "quickslotLowCountWarning", 0, 50,
                "Highlight visible item counts at or below this amount. Zero disables the warning.",
                nil, nil, function() return not settings.showQuickslotCount end),
            { type = "header", name = "Assignments" },
            Checkbox("Lock QuickSlot assignments", "lockQuickslotAssignments",
                "Prevent the HUD picker and dragging from changing assignments. You can still select and use filled slots."),
            SettingsChoice("Opening picker category", "quickslotPickerCategory", pickerChoices, pickerValues,
                "Choose where the assignment picker starts.", function() return settings.lockQuickslotAssignments end),
            { type = "button", name = "Reset QuickSlot bar layout",
                tooltip = "Restore the QuickSlot bar's default position and size.", disabled = ModeLocksLayout,
                func = function()
                    local panels = playerLayout.panels
                    panels:ResetTarget(panels.targets[quickslots.background])
                end },
        } },
        { name = "Party & Companion", controls = {
            { type = "header", name = "Party cards" },
            Checkbox("Party frames", "showGroup", "Show cards for your party members. Your companion has a separate switch."),
            SettingsChoice("Party members to show", "groupMemberVisibility",
                {"Everyone", "Online only", "Same area or instance"}, {"all", "online", "area"},
                "Filter party cards. The party leader always appears."),
            Checkbox("Show my own party card", "showOwnGroupCard", "Your card always appears when you lead the party."),
            SettingsChoice("Party card order", "groupMemberSort", {"ESO order", "Tank, healer, damage", "Name A–Z"},
                {"eso", "role", "name"}, "The party leader comes first. This sets the order for the other members."),
            SettingsChoice("Party member names", "groupNameFormat", {"Character names", "Account names"}, {"character", "account"},
                "Choose whether each party card identifies its member by character name or ESO account name."),
            Checkbox("Group member classes", "showGroupClasses", "Show each member's character class when ESO reports it."),
            Checkbox("Group member roles", "showGroupRoles", "Shows the name and icon of the role selected in ESO for each group member."),
            Checkbox("Group buffs reported by ESO", "showGroupBuffs",
                "Show the party member effects reported by ESO. Displayed effects can be limited by the game."),
            Checkbox("Group shield bars", "showGroupShield",
                "Show each party member's active absorption shield on their card."),
            Checkbox("Maximum group health", "groupMax",
                "Include a party member's maximum health alongside their current value."),
            Checkbox("Group health percentages", "groupPercent",
                "Include a party member's remaining health as a percentage."),
            { type = "header", name = "Party card actions" },
            Checkbox("Show group travel buttons", "showGroupTravel",
                "Show the shortcut to travel to a party member when travel is available."),
            Checkbox("Show Leave, Kick and Vote Kick buttons", "showGroupManagement",
                "Control the group-management shortcuts on the party cards. ESO's group menu still offers the available actions."),
            { type = "header", name = "Companion card" },
            Checkbox("Companion frame", "showCompanion", "Show your companion independently of the party frames.", true),
            Checkbox("Companion buffs reported by ESO", "showCompanionBuffs",
                "Show effects that ESO reports for your active companion."),
            Checkbox("Companion health percentage", "showCompanionPercent", "Include your companion's remaining health as a percentage.", true),
            Checkbox("Companion maximum health", "showCompanionMaxHealth", "Include your companion's maximum health alongside their current health.", false),
            Checkbox("Show companion while away", "showAwayCompanion", "Keep the companion card visible while your companion is unavailable."),
            Checkbox("Companion shield bar", "showCompanionShield",
                "Show shields on the regular companion card. Geurtsy Mode keeps its combat shield meter."),
            { type = "header", name = "Party low health alerts" },
            Checkbox("Low health alerts", "groupHealthAlerts",
                "Pulse party cards when a member's health falls below the selected threshold."),
            Slider("Low health alert threshold (%)", "groupHealthAlertThreshold", 1, 100,
                "Group frames pulse when the member's health falls below this percentage."),
            {
                type = "button", name = "Preview alert", reference = GROUP_PREVIEW_BUTTON,
                tooltip = "Watch a sample party member drop below the chosen health threshold.",
                disabled = function() return not settings.groupHealthAlerts end,
                func = ToggleGroupPreview,
            },
            { type = "custom", minHeight = 0, maxHeight = 250, createFunc = CreateGroupPreview },
        } },
        { name = "FPS and Ping", controls = {
            Checkbox("FPS and Ping monitor", "showPerformanceMonitor",
                "Show the HUD performance monitor with its enabled FPS, latency and history readouts."),
            CombatVisibility("FPS and Ping visibility", "performanceCombatVisibility",
                "Choose whether the custom performance monitor appears in combat, out of combat or at all times."),
            Checkbox("Show live FPS", "performanceShowFps", "Show the current frame rate in frames per second."),
            Checkbox("Show live ping", "performanceShowPing", "Show live server latency in the performance monitor."),
            Slider("Low FPS warning", "performanceWarnFps", 0, 120, "Highlight FPS at or below this value. Zero disables the warning.",
                nil, nil, function() return not settings.performanceShowFps end),
            Slider("High ping warning (ms)", "performanceWarnPing", 0, 500, "Highlight ping at or above this value. Zero disables the warning.",
                5, nil, function() return not settings.performanceShowPing end),
            { type = "header", name = "History" },
            Checkbox("Performance history", "performanceShowHistory",
                "Collect recent performance samples and make their chart or peak ping available."),
            Checkbox("Expand history in Geurtsy Mode", "performanceExpandInGeurtsy",
                "Open the history display automatically while Geurtsy Mode is active."),
            Checkbox("Expand history outside Geurtsy Mode", "performanceMonitorExpanded",
                "Keep the history display open on the regular HUD."),
            SettingsChoice("History chart", "performanceGraphMetric", {"Frame time", "Latency"}, {"frame", "ping"},
                "Graph frame duration or server latency using the recent samples."),
            { type = "button", name = "Reset FPS and Ping layout",
                tooltip = "Restore the performance monitor's default position and size.", disabled = ModeLocksLayout,
                func = function()
                    playerLayout.panels:ResetTarget(playerLayout.performanceMonitor.layoutTarget)
                end },
        } },
        { name = "Target Info", controls = {
            Checkbox("Target information", "showTargetInfo",
                "Show name, health and other enabled information about the crosshair target."),
            SettingsChoice("Targets to show", "targetInfoFilter",
                {"All targets", "Hostile only", "Hostile and neutral", "Players only", "NPCs only"},
                {"all", "hostile", "threats", "players", "npcs"},
                "Limit which units qualify for Target Info based on reaction or whether they are a player."),
            CombatVisibility("Target Info visibility", "targetInfoCombatVisibility",
                "Choose when Target Info can appear. The target filter still applies."),
            Checkbox("Keep the last target when looking away", "targetRememberLast",
                "Keep the last eligible target visible after you move the crosshair away."),
            { type = "header", name = "Health and effects" },
            SettingsChoice("Target health numbers", "targetHealthReadout",
                {"Current / maximum and percentage", "Current / maximum", "Percentage", "Hidden"},
                {"both", "numbers", "percent", "none"}, "Choose absolute health values, a percentage, both, or neither."),
            Checkbox("Target health bar", "targetShowHealthBar",
                "Draw the target's remaining health as a bar behind its readout."),
            Checkbox("Target shield", "targetShowShield",
                "Display the target's active absorption shield when ESO reports it."),
            Checkbox("Target debuffs", "targetShowDebuffs", "Show harmful effects currently applied to the target."),
            SettingsChoice("Target debuffs to show", "targetDebuffSource",
                {"Everyone's debuffs", "My debuffs only"}, {"all", "mine"}, "Choose whether to show your own debuffs or also those applied by others.",
                function() return not settings.targetShowDebuffs end),
        } },
        { name = "Upkeep Panel", controls = {
            Checkbox("Upkeep panel", "showIndicators", "Food, equipment condition, inventory space and shortcuts."),
            { type = "header", name = "Status readouts" },
            Checkbox("Food and drink status", "showUpkeepFood",
                "Show your active food or drink buff status, including when you have no buff."),
            Checkbox("Equipment condition", "showUpkeepGear",
                "Show the condition of worn equipment and any durability warning."),
            Checkbox("Backpack capacity", "showUpkeepBackpack",
                "Show backpack capacity so you can see when it is nearly full."),
            Checkbox("Bank capacity", "showUpkeepBank", "Show how much bank storage is in use."),
            { type = "header", name = "Countdown and warnings" },
            Checkbox("Food and drink countdown", "showFoodCountdown", "Show the time remaining on your active food or drink buff.", nil, UpkeepReadoutDisabled("showUpkeepFood")),
            Slider("Food and drink warning (minutes left)", "foodExpiryWarningMinutes", 0, 15,
                "Highlight the current buff when it is about to expire. Zero disables the early warning.",
                nil, nil, UpkeepReadoutDisabled("showUpkeepFood")),
            Slider("Repair warning threshold (%)", "repairWarningPercent", 1, 100,
                "Warns when any equipped item's durability falls below this percentage.",
                nil, nil, UpkeepReadoutDisabled("showUpkeepGear")),
            Slider("Low backpack space warning (free slots)", "lowBagSpaceWarning", 0, 30,
                "Highlight backpack capacity when free slots reach this number. Zero disables the warning.",
                nil, nil, UpkeepReadoutDisabled("showUpkeepBackpack")),
            { type = "header", name = "Shortcuts" },
            Checkbox("Eat, Drink and Repair buttons", "showInventoryShortcuts",
                "Enable the Upkeep shortcuts for food, drinks and equipment repairs."),
            Checkbox("Reload UI button", "showReloadButton", "Show a shortcut on the Upkeep panel to reload ESO's interface."),
            {
                type = "button", name = "Reset indicator position",
                    tooltip = "Restore the Upkeep panel's default position.", disabled = ModeLocksLayout,
                func = function()
                    local panels = playerLayout.panels
                    panels:ResetTarget(panels.targets[indicators.control], true)
                end,
            },
        } },
        { name = "Quest Tracker", controls = {
            Checkbox("Quest tracker", "showQuestTracker", "Show the journal and quest actions on the HUD."),
            SettingsChoice("Quests to show", "questTrackerView",
                {"Focused quest", "Tracked quests", "Ready to turn in", "All quests"}, {"focused", "tracked", "ending", "all"},
                "Focused quest uses the first tracked quest when no quest has focus. This setting only changes the HUD list."),
            Checkbox("Hide the tracker when this view is empty", "hideEmptyQuestTracker",
                "Hide the whole tracker when no quests match the selected view."),
            { type = "header", name = "Quest rows" },
            Checkbox("Show quest objectives", "showQuestObjectives",
                "Display objective text below each quest name in the tracker."),
            Checkbox("Show quest locations", "showQuestLocation",
                "Show the area or point of interest for each quest."),
            Checkbox("Quest details on hover", "showQuestHoverDetails", "Show extra quest information when you hover a row."),
            Checkbox("Show Travel to Quest buttons", "showQuestTravelButton",
                "Show travel shortcuts for eligible quests with a known destination."),
            Slider("Quest tracker size (%)", "questTrackerScale", 75, 175,
                "Resize the quest tracker and its text independently of the rest of the HUD.", 5),
            {
                type = "button", name = "Reset quest tracker layout",
                    tooltip = "Restore the tracker to its default size and position.", disabled = ModeLocksLayout,
                func = function()
                    playerLayout.panels:ResetTarget(hud.questTracker.layoutTarget)
                end,
            },
            { type = "header", name = "Navigation markers" },
            Checkbox("Hide unfinished quests", "hideUnfinishedQuests",
                "Filter compass and world map quest markers. Focused quests, turn-ins and explicit Show choices stay visible."),
        } },
        { name = "Loot Log", controls = {
            Checkbox("Show Loot Log panel", "showLootLog",
                "Show the reward history panel. Recording can continue while the panel is hidden."),
            { type = "header", name = "History view" },
            { type = "dropdown", name = "Show saved rewards", settingKey = "lootHistoryFilter", default = DEFAULTS.lootHistoryFilter,
                choices = lootChoices, choicesValues = lootValues,
                tooltip = "Filter the records you see. Recording preferences and saved rewards are kept separately.",
                getFunc = function() return settings.lootHistoryFilter end,
                setFunc = function(value) playerLayout.lootLog:SetHistoryFilter(value) end },
            Checkbox("Current character only", "lootHistoryCharacterOnly",
                "View rewards from the character you are playing. Older rewards are matched by character name."),
            playerLayout.lootLog:LimitOption(),
            { type = "header", name = "Recording" },
            Checkbox("Record new rewards", "recordLoot", "Pause recording without clearing your history. Recording can continue while the panel is hidden."),
            { type = "header", name = "Record these rewards" },
            Checkbox("Items", "recordLootItems", "Record ordinary item rewards in Loot Log history."),
            Checkbox("Quest items", "recordLootQuestItems", "Record quest-item pickups in Loot Log history."),
            Checkbox("Currency", "recordLootCurrency", "Record gold and other currency gains reported by ESO."),
            Checkbox("Player XP", "recordLootPlayerXP", "Record experience gained by your character."),
            Checkbox("Companion XP", "recordLootCompanionXP", "Record experience gained by your active companion."),
            Checkbox("Antiquity leads", "recordLootLeads", "Record new leads found for the Antiquities system."),
            Checkbox("Collectibles", "recordLootCollectibles", "Record collectible unlocks reported by ESO."),
            { type = "button", name = "Reset Loot Log layout",
                tooltip = "Restore the Loot Log panel's default size and position.", disabled = ModeLocksLayout, func = ResetLootLayout },
        } },
        { name = "Chat", controls = {
            { type = "header", name = "Combat chat cards" },
            Checkbox("Use combat chat cards", "showCombatChatCards",
                "Show recent messages from the active keyboard chat tab as cards during Geurtsy Mode combat. Turn this off to keep the chat window."),
            Slider("Reading time (seconds)", "combatChatReadSeconds", 1, 20, "Time each card stays fully visible.",
                nil, nil, CombatCardsDisabled),
            Slider("Message text size", "combatChatFontSize", 10, 24, "Set the lettering size inside combat chat cards.", nil, nil, CombatCardsDisabled),
            Slider("Combat card opacity (%)", "combatChatOpacity", 20, 100, "Set how transparent combat cards are while displayed.", nil, nil, CombatCardsDisabled),
            { type = "header", name = "Chat window appearance" },
            Checkbox("Beast ChatBox", "showMatrixChat", "Uses the Beast ChatBox in the Matrix HUD. Geurtsy Mode keeps the Beast ChatBox docked."),
            Slider("Geurtsy Mode ChatBox height (%)", "geurtsyChatHeightPercent", 50, 150,
                "150% is the default height. The ChatBox stays anchored at the bottom and reserves room for the Group panel.",
                5, nil, function() return not playerLayout:IsMode() end),
            Checkbox("Matrix chat font", "showMatrixChatFont", "Uses the resource panel's monospace typeface at your chosen chat text size."),
            Slider("Frame opacity (%)", "chatOpacity", 0, 100, "Sets the opacity of the Beast ChatBox frame."),
            Slider("Idle fade amount (%)", "chatFadeAmount", 0, 100,
                "Dims the Matrix frame, messages, and buttons together when idle. A minimum brightness keeps them visible."),
        } },
        { name = "Appearance", controls = {
            {
                type = "dropdown", name = "HUD theme",
                    tooltip = "Choose the colours and styling used across the ESO Beast HUD.", default = DEFAULTS.hudTheme,
                choices = {"Matrix", "Woodland", "Dark Woodland"}, choicesValues = {"matrix", "woodland", "dark"},
                getFunc = function() return settings.hudTheme end,
                setFunc = function(value) SetOption("hudTheme", value) end,
            },
            enabled, scale, opacity,
            { type = "header", name = "Defaults" },
            {
                type = "button", name = "Reset ESO Beast UI settings",
                    tooltip = "Restore the HUD defaults and custom panel positions. Your recorded rewards are kept.", isDangerous = true,
                warning = "Restore the default ESO Beast UI settings and positions?",
                func = function()
                    for key, value in pairs(DEFAULTS) do
                        if key ~= "lootLogEntries" and key ~= "lootLogLimit" then
                            settings[key] = playerLayout.CopyDefault(value)
                        end
                    end
                    playerLayout.editor.saved = settings.geurtsyLayout
                    ResetLootLayout()
                    settings.showCompanion, settings.showCompanionPercent, settings.showCompanionMaxHealth = true, true, false
                    settings.interactionPosition, settings.cursorKeyPosition, settings.compassPosition = nil, nil, nil
                    hud.questTracker:Anchor()
                    SetOption("enabled", DEFAULTS.enabled)
                end,
            },
        } },
    }

    local panelScales = {}
    for _, panel in ipairs({
        {"Player attributes", "attributes"}, {"Player buffs", "buffs"}, {"Ability bars", "abilities"},
        {"QuickSlots", "quickslots"}, {"Party frames", "group"}, {"Solo companion frame", "companion"},
        {"Upkeep panel", "upkeep"}, {"FPS and Ping monitor", "performanceMonitor"}, {"Interaction panel", "interaction"}, {"Cursor Key", "cursor"},
        {"Loot Log", "loot"}, {"Chat frame", "chat"}, {"Compass", "compass"},
    }) do
        local label, key = unpack(panel)
        panelScales[#panelScales + 1] = {
            type = "slider", name = label .. " scale (%)", min = 65, max = 175, step = 1,
            default = math.floor((DEFAULTS.panelScales[key] or 1) * 100 + 0.5),
            tooltip = key == "companion" and "Sets the companion frame size when it appears by itself."
                or "Set this panel's size independently of its neighbours.",
            disabled = ModeLocksLayout,
            getFunc = function() return math.floor(playerLayout.panels:Scale(key) * 100 + 0.5) end,
            setFunc = function(value)
                settings.panelScales[key] = value / 100
                ApplySettings()
            end,
        }
    end
    panelScales[#panelScales + 1] = {
        type = "button", name = "Reset individual panel scales",
            tooltip = "Restore the default sizes for panels with individual scale settings.", disabled = ModeLocksLayout,
        func = function()
            settings.panelScales = playerLayout.CopyDefault(DEFAULTS.panelScales)
            ApplySettings()
        end,
    }

    local advancedGroups = {
        {name = "Geurtsy Mode", controls = {
            Slider("Exploration and combat transition (ms)", "geurtsyTransitionMs", 0, 1200,
                "Choose how quickly Geurtsy Mode switches layouts. Zero switches instantly.", 20),
        } },
        {name = "Individual panel scales", controls = panelScales},
        { name = "Player attributes and alerts", controls = {
            Slider("Health and Shield width (%)", "healthSectionWidth", 100, 200,
                "Widens the center attribute column containing Health and Shield."),
            Slider("Player low health panel growth (%)", "playerHealthAlertGrowth", 0, 50,
                "Increases the attribute panel's width and height during resource alerts outside Geurtsy Mode."),
            Slider("Player low health flash speed (%)", "playerHealthAlertFlashSpeed", 0, 200,
                "Sets the flash speed for resource alerts. In Geurtsy Mode only low health flashes. Zero keeps the highlight steady."),
            ColorPicker("Player low health flash colour", "playerHealthAlertColor", "Sets the border colour and background tint of the low health warning."),
            {
                type = "dropdown", name = "Primary stat", default = DEFAULTS.primaryStat,
                choices = {"Magicka", "Stamina"}, choicesValues = {"magicka", "stamina"},
                tooltip = "Health alerts come first. The primary stat takes priority when both Magicka and Stamina are low.",
                getFunc = function() return settings.primaryStat end,
                setFunc = function(value) SetOption("primaryStat", value) end,
            },
        } },
        { name = "Player Buffs", controls = {
            { type = "header", name = "Effect categories" },
            Checkbox("Long-duration buffs", "showLongPlayerBuffs", "Include temporary buffs that last at least 15 minutes."),
            Checkbox("Mundus boons", "showMundusBuffs", "Include the active Mundus Stone boon among your player effects."),
            Checkbox("ESO Plus membership effect", "showESOPlusBuff", "Show the membership effect while ESO Plus is active."),
            Checkbox("Other effects reported by ESO", "showArtificialPlayerEffects",
                "Include extra effects from ESO's artificial-effect list. Recall and active ESO Plus membership have their own switches."),
            { type = "header", name = "Bar layout and timers" },
            Slider("Player buff icons per row", "playerBuffColumns", 4, 12,
                "Set how many player effect icons fit across one row."),
            Slider("Maximum player buff rows", "playerBuffRows", 1, 2,
                "Limit the number of rows the player effect bar can use."),
            SettingsChoice("Player buff row alignment", "playerBuffAlignment", {"Left", "Centered", "Right"},
                {"left", "center", "right"}, "Choose where shorter rows align within the width of the player buff bar."),
            Checkbox("Show hidden-effect count", "showPlayerBuffOverflow",
                "Use the final tile to show how many additional effects are off the bar. Hover that tile for their names."),
            SettingsChoice("Player buff countdown format", "playerBuffTimeFormat", {"Compact", "Minutes and seconds"},
                {"compact", "clock"}, "Effects lasting an hour or longer display hours.",
                function() return not settings.showBuffTimers end),
            Slider("Highlight expiring buffs (seconds left)", "playerBuffExpiryWarning", 0, 30,
                "Highlight visible countdowns at or below this time. Zero disables the highlight.",
                nil, nil, function() return not settings.showBuffTimers end),
            { type = "header", name = "Effect tooltips" },
            Checkbox("Show effect descriptions", "showBuffDescriptions", "Applies to player and party tooltips."),
            Checkbox("Show effect timing details", "showBuffTooltipTiming", "Applies to player and party tooltips."),
            Checkbox("Show when you applied an effect", "showBuffTooltipSource", "Applies to player and party tooltips."),
            Checkbox("Buff ability IDs in tooltips", "showBuffAbilityIds",
                "Include ESO's numeric effect identifier when inspecting a buff or debuff."),
        } },
        { name = "Ability Bars", controls = {
            { type = "header", name = "Counters and tiles" },
            Checkbox("Show tenths of a second below 3 seconds", "skillTimerTenths", "Show one decimal place during the final three seconds of an ability countdown.", nil,
                function() return not (settings.showSkillDurations or settings.showSkillCooldowns) end),
            Checkbox("Include global ability cooldowns", "showGlobalSkillCooldown", "Include ESO's shared cooldown in the ability cooldown readouts.", nil,
                function() return not settings.showSkillCooldowns end),
            Checkbox("Keep timed abilities bright on the inactive bar", "keepTimedBackBarBright",
                "Keep inactive-bar icons at full brightness while their effects are still running."),
            Slider("Active effect icon size (%)", "skillActiveIconScale", 60, 100, "Set how small an ability icon becomes while its timed effect runs.", 5, nil,
                function() return not settings.animateSkillTiles end),
            Slider("Expiry pulse icon size (%)", "skillExpiryIconScale", 100, 175, "Set the largest size an ability icon reaches during the expiry pulse.", 5, nil,
                function() return not settings.animateSkillTiles end),
            Slider("Ability duration bar thickness", "skillDurationBarWidth", 3, 9,
                "Changes the width of the vertical duration bars and the preview."),
            ColorPicker("Ability duration bar colour", "skillDurationBarColor", "Sets the colour of the vertical duration bars on both skill bars."),
            Slider("Ability expiry pulse (seconds)", "skillExpiryPulseSeconds", 0.1, 3,
                "Sets how long an ability expands and eases back to normal after its effect ends.", 0.1, 1,
                function() return not settings.animateSkillTiles end),
            Slider("Inactive skill bar opacity (%)", "backBarOpacity", 25, 100,
                "Sets the opacity of inactive ability icons and hotkeys. Counters use the HUD opacity setting."),
            { type = "header", name = "Floating expiry alerts" },
            CombatVisibility("Expiry alert combat visibility", "skillExpiryCombatVisibility",
                "Choose when floating ability expiry alerts can appear."),
            SettingsChoice("Floating alert position", "skillExpiryAlertPosition",
                {"Above player HUD", "Top of screen"}, {"hud", "top"},
                    "Place floating expiry alerts above the player HUD or along the top edge."),
            Slider("Floating ability alert size (%)", "skillExpiryAlertSize", 75, 200,
                "Scales the whole floating alert, including its icon, text and hotkey."),
            Slider("Floating alert display time (seconds)", "skillExpiryAlertSeconds", 0.5, 5, "Set how long each floating expiry alert remains on screen, including its fades.", 0.5, 1),
            Slider("Maximum visible expiry alerts", "skillExpiryAlertLimit", 1, 6,
                "Limit how many floating expiry alerts can be shown at once."),
            Checkbox("Show the ability hotkey on alerts", "showSkillAlertHotkey",
                "Show the ability's assigned key on the floating expiry alert."),
            Checkbox("Show the expired effect's duration", "showSkillAlertElapsed",
                "Include the length of the effect that just ended on the alert."),
        } },
        { name = "QuickSlots", controls = {
            { type = "header", name = "Bar details" },
            Checkbox("Highlight the selected slot on the wheel", "highlightSelectedQuickslot", "Mark the wheel slot assigned to the active QuickSlot key.", nil,
                function() return not settings.showQuickslotWheel end),
            Checkbox("Show a plus on empty QuickSlots", "showEmptyQuickslotHint", "Mark unassigned wheel slots with a plus sign so you can find a slot to fill.", nil,
                function() return settings.lockQuickslotAssignments end),
            SettingsChoice("QuickSlot counter priority", "quickslotCounterPriority",
                {"Cooldown first", "Item count first"}, {"cooldown", "count"},
                "Choose what the slot displays when it has both an item count and a cooldown.",
                function() return not (settings.showQuickslotCount and settings.showQuickslotCooldowns) end),
            Checkbox("Allow dragging QuickSlot assignments", "allowQuickslotDrag",
                "Move or swap assignments by dragging wheel slots.", nil,
                function() return settings.lockQuickslotAssignments or not settings.showQuickslotWheel end),
            { type = "header", name = "Assignment picker" },
            Slider("QuickSlot picker size (%)", "quickslotPickerScale", 75, 125,
                "Resize the picker. It shrinks to fit smaller screens.", 5),
            SettingsChoice("QuickSlot picker sort order", "quickslotPickerSort",
                {"Name A–Z", "Name Z–A", "Largest item stacks first"}, {"ascending", "descending", "stack"},
                    "Choose the alphabetical order of items and actions listed in the picker."),
            Checkbox("Focus search when the picker opens", "focusQuickslotSearch",
                "Start typing a search as soon as the picker opens."),
            Checkbox("Keep the last picker search for this session", "rememberQuickslotSearch",
                "Reuse your search when reopening the picker until you log out or reload the UI."),
            Checkbox("Keep picker open after assigning a QuickSlot", "keepQuickslotPickerOpen",
                "Stay on the current slot and browse alternatives after a successful assignment."),
        } },
        { name = "Party & Companion", controls = {
            { type = "header", name = "Party layout and labels" },
            Slider("Party cards per column", "groupRowsPerColumn", 3, 12,
                "Choose how many cards stack before starting the next column outside Geurtsy Mode.", nil, nil, ModeLocksLayout),
            Checkbox("Show the party count heading", "showGroupHeading",
                "Show the party heading and member count above the standard party cards."),
            Checkbox("Show player levels and Champion Points", "showGroupLevels",
                "Add character level or Champion Points to the party member labels."),
            Checkbox("Mark the party leader", "showGroupLeaderMark",
                "Mark the leader's card so it is easy to identify in the party list."),
            SettingsChoice("Companion position in the stack", "companionPlacement", {"Before party cards", "After party cards"},
                {"first", "last"}, "Choose the companion's position outside Geurtsy Mode.",
                function() return ModeLocksLayout() or not settings.showCompanion end),
            { type = "header", name = "Alert details" },
            Checkbox("Alert for defeated party members", "alertDefeatedGroupMembers", "Keep defeated party members highlighted even when they do not meet an ordinary low-health condition.", nil,
                function() return not settings.groupHealthAlerts end),
            Slider("Low health flash speed (%)", "groupHealthAlertFlashSpeed", 0, 200,
                "Higher values pulse faster. Zero keeps the highlight steady."),
            ColorPicker("Low health flash colour", "groupHealthAlertColor", "Sets the border colour and background tint during a low health alert."),
            { type = "header", name = "Party and companion buffs" },
            Checkbox("Include permanent buffs on party and companion cards", "showGroupPermanentBuffs",
                "Include party and companion effects with no expiry time."),
            Checkbox("Show buff countdowns on party and companion cards", "showGroupBuffTimers",
                "Show the remaining time on temporary party and companion effects."),
            Checkbox("Show buff stack counts on party and companion cards", "showGroupBuffStacks",
                "Display stack numbers on party and companion effects that accumulate."),
            Checkbox("Show buff hover tooltips on party and companion cards", "groupBuffTooltips",
                "Hover party or companion buff icons to see their available details."),
        } },
        { name = "FPS and Ping", controls = {
            { type = "header", name = "Performance history" },
            SettingsChoice("History time window", "performanceHistorySeconds",
                {"15 seconds", "30 seconds", "1 minute", "2 minutes"}, {15, 30, 60, 120},
                "Longer windows group more samples into each column."),
            Checkbox("Show the history chart", "performanceShowGraph",
                "Draw the selected metric in the expanded history display."),
            Checkbox("Show peak ping in history", "performanceShowPeakPing",
                "Show the highest server latency observed in the selected history window."),
            Checkbox("Show the history expand button", "performanceShowHistoryButton",
                "Show the expand and collapse button outside Geurtsy Mode."),
            { type = "header", name = "Chart details" },
            Checkbox("Show the chart reference line", "performanceShowGuide",
                "Draw a reference line on the chart for your target FPS or latency threshold."),
            Slider("Frame time chart ceiling (ms)", "performanceFrameCeiling", 25, 100, "Set the highest frame duration the chart can draw. Higher readings fill the column.", 5, nil,
                function() return settings.performanceGraphMetric ~= "frame" end),
            Slider("Latency chart ceiling (ms)", "performanceLatencyCeiling", 100, 750, "Set the highest server latency the chart can draw. Higher readings fill the column.", 25, nil,
                function() return settings.performanceGraphMetric ~= "ping" end),
            SettingsChoice("Frame chart reference FPS", "performanceReferenceFps",
                {"30 FPS", "60 FPS", "120 FPS"}, {30, 60, 120}, "Choose the frame rate represented by the horizontal guide on the frame-time chart.",
                function() return not settings.performanceShowGuide or settings.performanceGraphMetric ~= "frame" end),
            { type = "header", name = "Live numbers" },
            Slider("Live reading refresh interval (ms)", "performanceUpdateMs", 100, 2000,
                "Choose how often FPS and ping numbers are read. Frame time still samples each frame.", 50),
            Checkbox("Show milliseconds beside live ping", "performanceShowPingUnits", "Append ms to the live ping number."),
        } },
        { name = "Target Info", controls = {
            { type = "header", name = "Details" },
            Checkbox("Show the target's level or Champion Points", "targetShowLevel",
                "Display the target's character level or Champion Points when available."),
            Checkbox("Show the target's marker icon", "targetShowMarker", "Show the ESO target marker assigned to the unit."),
            Checkbox("Show friendly, neutral or hostile status", "targetShowReaction",
                "Label the target as friendly, neutral or hostile when ESO can identify its reaction."),
            Checkbox("Show NPC difficulty", "targetShowDifficulty",
                "Show a creature's difficulty classification when ESO provides one."),
            Checkbox("Show account, alliance or NPC caption", "targetShowIdentity",
                "Show the target's extra identity line, such as an account name, alliance or NPC caption."),
            Checkbox("Show player titles", "targetShowTitle", "Include a player target's equipped title."),
            Checkbox("Show who the enemy is targeting", "targetShowTargetsTarget",
                "Show the unit the enemy is currently targeting when ESO reports it."),
            { type = "header", name = "Layout and memory" },
            Checkbox("Show a No target card", "targetShowEmpty",
                "Keep an empty card visible when you are looking at nothing and have no remembered target."),
            Slider("Keep the last target for (seconds)", "targetMemorySeconds", 0, 60,
                "Zero keeps the preview until the next target or area change.",
                nil, nil, function() return not settings.targetRememberLast end),
            Slider("Target width relative to Upkeep (%)", "targetWidthPercent", 75, 125,
                "Size Target Info as a percentage of the Upkeep panel's width."),
            Slider("Target size increase in combat (%)", "targetCombatGrowth", 0, 50,
                "Enlarge Target Info by this amount during combat."),
            Checkbox("Colour the health bar by target reaction", "targetUseReactionHealthColor",
                "Tint the target health bar according to whether the target is friendly, neutral or hostile."),
            { type = "header", name = "Debuff readouts" },
            Checkbox("Show target debuff countdowns", "targetDebuffTimers",
                "Put remaining-effect times on the target's debuff icons."),
            Checkbox("Show target debuff stack counts", "targetDebuffStacks",
                "Display the number of stacks on target debuffs that accumulate."),
            Checkbox("Show target debuff hover tooltips", "targetDebuffTooltips",
                "Hover debuff icons on Target Info to inspect their effect details."),
            Slider("Maximum target debuffs per row", "targetDebuffLimit", 3, 9,
                "Limit how many debuff icons can fit on the target's row."),
            Checkbox("Show hidden target debuff count", "targetDebuffOverflow",
                "Show how many additional debuffs were left off the row."),
        } },
        { name = "Upkeep panel", controls = {
            { type = "header", name = "Readout formats" },
            SettingsChoice("Food countdown format", "upkeepFoodTimerFormat", {"Clock", "Compact"}, {"clock", "compact"},
                "Compact timers show whole minutes or hours for longer buffs.", function()
                    return not settings.showIndicators or not settings.showUpkeepFood or not settings.showFoodCountdown
                end),
            SettingsChoice("Equipment condition format", "upkeepGearFormat", {"Theme default", "Percentage only"}, {"theme", "percent"},
                "Woodland normally shows the repair status alongside the percentage. Matrix always shows the percentage.",
                UpkeepReadoutDisabled("showUpkeepGear")),
            SettingsChoice("Backpack and bank capacity format", "upkeepCapacityFormat",
                {"Used / total slots", "Free slots", "Percentage used"}, {"used", "free", "percent"},
                "Choose how both capacity readouts show space.", function()
                    return not settings.showIndicators or not (settings.showUpkeepBackpack or settings.showUpkeepBank)
                end),
            Checkbox("Show Matrix readout dividers", "showUpkeepDividers", "Add separators between status readouts in the Matrix Upkeep panel.", nil, function()
                return not settings.showIndicators or activePalette ~= THEMES.matrix
            end),
            { type = "header", name = "Warnings" },
            Checkbox("Highlight missing food or drink", "warnMissingFood",
                "Highlight the food status and pulse Eat or Drink in the Warning Panel."),
            Slider("Low bank space warning (free slots)", "lowBankSpaceWarning", 0, 50,
                "Highlight bank capacity when free slots reach this number. Zero disables the warning.",
                nil, nil, UpkeepReadoutDisabled("showUpkeepBank")),
            { type = "header", name = "Inventory shortcut buttons" },
            Checkbox("Show Eat button", "showEatShortcut", "Show the button for choosing and consuming food from Upkeep.", nil, UpkeepReadoutDisabled("showInventoryShortcuts")),
            Checkbox("Show Drink button", "showDrinkShortcut", "Show the button for choosing and consuming a drink from Upkeep.", nil, UpkeepReadoutDisabled("showInventoryShortcuts")),
            Checkbox("Show Repair button", "showRepairShortcut", "Show the equipment repair shortcut in the Upkeep panel.", nil, UpkeepReadoutDisabled("showInventoryShortcuts")),
        } },
        { name = "Quest Tracker", controls = {
            { type = "header", name = "List and objectives" },
            SettingsChoice("Quest list order", "questTrackerSort",
                {"Journal order", "Name A–Z", "Turn-ins first"}, {"journal", "name", "ending"},
                "The focused quest stays on top in every order."),
            Slider("Maximum quests per page", "questTrackerPageLimit", 0, 15,
                "Zero uses the panel height to choose how many quests fit."),
            Slider("Objective text lines", "questObjectiveLines", 1, 4,
                "Reserve this many lines for each objective.", nil, nil, function() return not settings.showQuestObjectives end),
            Checkbox("Append objective progress counts", "showQuestObjectiveProgress",
                "Add counts such as 2/5 to objectives with multiple targets.", nil, function() return not settings.showQuestObjectives end),
            { type = "header", name = "Quest row buttons" },
            Checkbox("Show Track and Untrack buttons", "showQuestTrackButton",
                "Let you track or untrack a quest directly from its tracker row."),
            Checkbox("Show per-quest marker buttons", "showQuestPinsButton",
                "Let you change the marker visibility for each quest from its row."),
            Checkbox("Show journal Details buttons", "showQuestDetailsButton",
                "Show a shortcut from each quest row to its entry in the journal."),
            Checkbox("Show Abandon buttons", "showQuestAbandonButton",
                "Show a shortcut to abandon eligible quests from the tracker."),
            { type = "header", name = "Tracker footer" },
            Checkbox("Show unfinished quest marker toggle", "showQuestMarkerFilterButton",
                "Show a tracker shortcut to toggle markers for unfinished quests."),
            Checkbox("Show quest view toggle", "showQuestViewButton",
                "Show a tracker shortcut for cycling between quest views."),
        } },
        { name = "Quest marker colours", controls = {
            ColorPicker("Tracked quest marker colour", "trackedQuestMarkerColor",
                "Changes tracked quest colours when the ESOBeast Minimap is disabled.", hud.questTracker.UsesFixedQuestReticles),
            ColorPicker("Untracked quest marker colour", "untrackedQuestMarkerColor",
                "Changes untracked turn-in colours when the ESOBeast Minimap is disabled.", hud.questTracker.UsesFixedQuestReticles),
            ColorPicker("Unfinished quest marker colour", "unfinishedQuestMarkerColor",
                "Changes untracked objective colours when the ESOBeast Minimap is disabled.", hud.questTracker.UsesFixedQuestReticles),
        } },
        { name = "Interaction & Cursor", controls = {
            { type = "header", name = "Prompt details" },
            Checkbox("Use the HUD player actions menu", "useHudPlayerActions",
                "With player prompts enabled, open a button list. Turn off to keep ESO's radial menu."),
            Checkbox("Use HUD respawn prompts", "showHudRespawnPrompt",
                "Show respawn options in the interaction panel when the full-screen death recap is closed."),
            Checkbox("Show interaction key badges", "showInteractionKeyBadges",
                "Display the assigned input next to supported interaction prompts."),
            Checkbox("Show extra interaction text", "showInteractionDetail",
                "Ownership, criminal action, and unavailable warnings stay visible."),
            Checkbox("Animate new interactions", "animateInteractionPrompts",
                "Animate prompts as you look at a new object or player."),
            Checkbox("Show the quest name in travel confirmations", "showTravelQuestName",
                "Identify the quest that prompted travel in the custom confirmation dialog."),
            { type = "header", name = "Cursor Key panel" },
            Checkbox("Show setup help when the cursor key is unbound", "showCursorSetupHint",
                "Explain how to bind Cursor Key while no key is assigned."),
            Checkbox("Show the Hide button on Cursor Key", "showCursorHideButton",
                "Show a button that hides the Cursor Key widget."),
            Checkbox("Show the Bind button when a cursor key is set", "showCursorBindWhenBound",
                "Keep the Bind button available so you can change an existing Cursor Key binding."),
            { type = "header", name = "Crosshair position" },
            Slider("Crosshair horizontal offset", "interactionOffsetX", -300, 300,
                "Shifts the default Near the crosshair position. Reset the interaction panel position to clear a dragged position."),
            Slider("Crosshair vertical offset", "interactionOffsetY", -300, 300,
                "Shifts the default Near the crosshair position. Reset the interaction panel position to clear a dragged position."),
        } },
        { name = "Death Recap", controls = {
            { type = "header", name = "Combat history" },
            SettingsChoice("Combat event order", "deathRecapEventOrder",
                {"Most recent first", "Oldest first", "Largest amount first"}, {"newest", "oldest", "largest"},
                    "Sort recap events by recency, chronological order or effect amount."),
            Checkbox("Remember changes made with the recap's time slider", "deathRecapRememberLookback",
                "Turn off to use the chosen time range again on the next death."),
            Checkbox("Show combat event icons", "deathRecapShowIcons",
                "Add icons beside combat events when the ability has one."),
            Checkbox("Show combat event source details", "deathRecapShowSource",
                "Identify who or what caused each recorded combat event."),
            Checkbox("Show the current health column", "deathRecapShowHealth",
                "Show your health at the time of each recorded combat event when available."),
            Checkbox("Show the current shield column", "deathRecapShowShield",
                "Show your available shield at the time of each recorded combat event."),
            { type = "header", name = "Respawn and equipment" },
            Checkbox("Show durability for individual pieces", "deathRecapShowEquipmentPieces", "List the durability of each worn piece when equipment details are enabled.", nil,
                function() return not settings.deathRecapShowEquipment end),
            Checkbox("Show Tel Var Stones lost", "deathRecapShowTelVar",
                "Show the number of Tel Var Stones lost on defeat, when applicable."),
            Checkbox("Show respawn key labels", "deathRecapShowRespawnKeys",
                "Show the current bindings on the available respawn choices."),
            { type = "header", name = "Screen and cursor" },
            Checkbox("Free the cursor when the recap opens", "deathRecapUnlockCursor",
                "Allow pointing and clicking as soon as the Death Recap opens."),
            Checkbox("Fade the recap in and out", "deathRecapAnimate", "Fade the Death Recap as it opens and closes."),
            Slider("Death Recap screen size (%)", "deathRecapViewportPercent", 65, 95,
                "Control how much of the screen the main recap can occupy."),
            Slider("Death Recap backdrop opacity (%)", "deathRecapBackdropOpacity", 0, 100,
                "Set how strongly the backdrop dims the world behind the recap."),
        } },
        { name = "Chat", controls = {
            { type = "header", name = "Combat card layout" },
            Checkbox("Show cards with chat minimized", "combatChatShowWhileMinimized", "Allow combat chat cards to appear when the chat window is minimized.", nil, CombatCardsDisabled),
            Slider("Maximum visible messages", "combatChatMaxCards", 1, 12,
                "The oldest cards make room when the limit or available space is reached.", nil, nil, CombatCardsDisabled),
            Slider("Maximum lines per message", "combatChatMaxLines", 0, 10,
                "Zero fits as many lines as the available space allows.", nil, nil, CombatCardsDisabled),
            Slider("Width (% of the chat window)", "combatChatWidthPercent", 50, 100, "Set card width relative to the chat window, with the left edge fixed.", 5, nil, CombatCardsDisabled),
            Slider("Stack height (% of the chat window)", "combatChatHeightPercent", 50, 100, "Limit how much of the chat window's height the card stack can occupy.", 5, nil, CombatCardsDisabled),
            Checkbox("Use HUD panel spacing", "combatChatUseHudGap", "Match the space between cards to your HUD panel spacing.", nil, CombatCardsDisabled),
            Slider("Spacing between cards", "combatChatGap", 0, 24, "Set the gap between cards when HUD panel spacing is turned off.", nil, nil,
                function() return CombatCardsDisabled() or settings.combatChatUseHudGap end),
            { type = "header", name = "Combat card animation" },
            Slider("Fade-in time (ms)", "combatChatFadeInMs", 0, 1000, "Zero shows cards immediately.", 10, nil, CombatCardsDisabled),
            Slider("Fade-out time (ms)", "combatChatFadeOutMs", 0, 2000, "Zero removes cards immediately.", 10, nil, CombatCardsDisabled),
            { type = "header", name = "Chat frame padding" },
            Slider("Top padding", "chatTopPadding", 0, 32, "Adds room above the chat tabs."),
            Slider("Side padding", "chatSidePadding", 0, 32, "Adds room at the left and right edges."),
            Slider("Bottom padding", "chatBottomPadding", 0, 32, "Adds room below the chat input."),
        } },
        { name = "Loot Log", controls = {
            { type = "dropdown", name = "History sort order",
                tooltip = "Choose whether matching rewards are listed from newest to oldest or oldest to newest.", settingKey = "lootHistoryOrder", default = DEFAULTS.lootHistoryOrder,
                choices = {"Newest first", "Oldest first"}, choicesValues = {"newest", "oldest"},
                getFunc = function() return settings.lootHistoryOrder end,
                setFunc = function(value) SetOption("lootHistoryOrder", value) end },
            Checkbox("Jump to new matching rewards", "lootFollowNewRewards",
                "Scroll to each newly recorded reward that matches the current view."),
            Checkbox("Show filter button on Loot Log", "showLootHistoryFilter",
                "Show a button in the log for changing which recorded rewards are shown."),
            Checkbox("Show reward icons", "showLootIcons", "Show item and reward icons alongside the log entries."),
            Checkbox("Show reward tooltips", "showLootTooltips", "Hover an entry to inspect its item or reward details."),
            Checkbox("Show character and zone in reward tooltips", "showLootTooltipContext", "Add the character and zone recorded for that reward to its tooltip.", nil,
                function() return not settings.showLootTooltips end),
            Checkbox("Show date and time in reward tooltips", "showLootTooltipTimestamp", "Add the reward's recorded date and time to its tooltip.", nil,
                function() return not settings.showLootTooltips end),
            { type = "header", name = "New rewards" },
            Checkbox("Pulse on new rewards", "lootLogPulse", "Briefly pulse the visible Loot Log when it receives a reward."),
            Slider("Highlight new rewards (seconds)", "lootLogHighlightSeconds", 0, 60,
                "Zero disables the recent reward highlight."),
        } },
        { name = "Panel layout", controls = {
            Slider("Player HUD width (%)", "playerWidth", 100, 150,
                "Stretch the regular player HUD horizontally without changing its height."),
            Slider("Player HUD height (%)", "playerHeight", 100, 150,
                "Resize the regular player HUD vertically without changing its width."),
            Slider("Group frame width (%)", "groupWidth", 100, 150,
                "Stretch party cards horizontally without changing their height."),
            Slider("Group frame height (%)", "groupHeight", 100, 150,
                "Resize party cards vertically without changing their width."),
            { type = "header", name = "HUD placement" },
            Slider("Player distance from bottom", "playerBottom", DEFAULTS.playerBottom, 380,
                "Raise the regular player HUD by increasing its distance from the bottom edge."),
            Slider("Group distance from left", "groupLeft", 0, 550, "Applies when Geurtsy Mode is off."),
            Slider("Group distance from top", "groupTop", 35, 360, "Applies when Geurtsy Mode is off."),
            spacing,
            { type = "header", name = "Section offsets" },
            {
                type = "description",
                text = "Adjust each section from its default position in the stack. Positive values move it right or down.",
            },
        } },
    }
    local layoutControls = advancedGroups[#advancedGroups].controls
    for _, id in ipairs({"buffs", "attributes", "quickslots", "abilities"}) do
        local section = playerLayout.sections[id]
        layoutControls[#layoutControls + 1] = Slider(section.name .. " horizontal", section.x, -1400, 1400,
            "Move this section left or right from its default position. Positive values move it right.")
        layoutControls[#layoutControls + 1] = Slider(section.name .. " vertical", section.y, -900, 900,
            "Move this section up or down from its default position. Positive values move it down.")
    end
    for _, control in ipairs(layoutControls) do
        if control.type == "slider" then control.disabled = ModeLocksLayout end
    end
    layoutControls[#layoutControls + 1] = {
        type = "button", name = "Reset section positions",
            tooltip = "Restore the order and offsets of the stacked player HUD sections.", disabled = ModeLocksLayout,
        func = function()
            settings.playerSectionOrder = DEFAULTS.playerSectionOrder
            for _, section in pairs(playerLayout.sections) do
                settings[section.x], settings[section.y] = DEFAULTS[section.x], DEFAULTS[section.y]
            end
            ApplySettings()
        end,
    }
    playerLayout:RegisterSettingsWindow(menu, quickSettings, features, advancedGroups)
    local shortcut = {
        type = "button", name = "Open ESO Beast UI settings",
        tooltip = "Open the themed menu for the HUD, Minimap and Geurts Tools.",
        func = function() playerLayout:OpenSettings() end,
    }
    local panelName = ADDON .. "Settings"
    menu:RegisterAddonPanel(panelName, {
        type = "panel", name = "Geurts ESO Beast", displayName = "|c62FFA6Geurts|r ESO Beast",
        keywords = "Geurts ESO Beast UI Matrix Woodland HUD settings",
    })
    menu:RegisterOptionControls(panelName, {shortcut})
    hud.settingsMenu.Register(ADDON, {{
        type = shortcut.type, name = shortcut.name, tooltip = shortcut.tooltip, func = shortcut.func,
    }})
end

local function OnSlashCommand(arguments)
    local command, option = (arguments or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "on" or command == "off" then
        SetOption("enabled", command == "on")
        d(DISPLAY_NAME .. (settings.enabled and " enabled." or " disabled."))
    elseif command == "geurtsy" then
        SetOption("geurtsyMode", not settings.geurtsyMode)
        d("Geurtsy Mode " .. (settings.geurtsyMode and "enabled." or "disabled."))
    elseif command == "edit" then
        playerLayout:EditGeurtsyLayout()
    elseif command == "debugcombat" then
        if option ~= "" and option ~= "on" and option ~= "off" then
            d("Usage: /esobeast debugcombat [on|off]")
            return
        end
        local preview = option ~= "off"
        if preview and not playerLayout:IsMode() then
            d("Enable Geurtsy Mode with /esobeast geurtsy before previewing the combat layout.")
            return
        end
        playerLayout.mode.debugCombat = preview or nil
        playerLayout:SyncMode(true)
        d(preview and "Geurtsy combat HUD preview enabled. Use /esobeast debugcombat off to exit."
            or "Geurtsy combat HUD now follows actual combat.")
    elseif THEMES[command] then
        SetOption("hudTheme", command)
        local names = { matrix = "Matrix", woodland = "Woodland", dark = "Dark Woodland" }
        d(DISPLAY_NAME .. " theme: " .. names[command])
    elseif not playerLayout:OpenSettings() then
        d(DISPLAY_NAME .. " commands: /esobeast on, off, geurtsy, edit, debugcombat [on|off], matrix, woodland, dark. LibAddonMenu is required for the settings panel.")
    end
end

function playerLayout.MigrateSectionOrder()
    if settings.playerSectionOrder then return end
    -- The old offsets swapped Quickslots and Resources using one character's panel heights.
    local defaultAttributes = settings.attributesOffsetY == 0 or settings.attributesOffsetY == 66.6238099203
    local defaultQuickslots = settings.quickslotsOffsetY == 0 or settings.quickslotsOffsetY == -120.9249660834
    if defaultAttributes and defaultQuickslots then
        settings.playerSectionOrder = DEFAULTS.playerSectionOrder
        settings.attributesOffsetY, settings.quickslotsOffsetY = 0, 0
    else
        settings.playerSectionOrder = "attributesFirst"
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    GeurtsESOBeastLog.Attach("HUD", "GeurtsWoodlandHUDVerboseLog")
    playerLayout.trace.Event("initialize", GetAPIVersion())
    local defaults = playerLayout.CopyDefault(DEFAULTS)
    defaults.interactionPlacement = nil -- Let existing profiles migrate their legacy toggle first.
    defaults.questTrackerView = nil
    defaults.geurtsyLayout = nil
    defaults.showCustomTravelConfirmation = nil
    defaults.playerSectionOrder = nil
    local partyBuffSettings = {
        showGroupPermanentBuffs = "showPermanentBuffs", showGroupBuffTimers = "showBuffTimers",
        showGroupBuffStacks = "showBuffStacks", groupBuffTooltips = "buffTooltips",
    }
    for key in pairs(partyBuffSettings) do defaults[key] = nil end
    -- Layout and display preferences are shared deliberately across megaservers.
    -- Loot history is account-wide by design and uses character IDs for character filtering.
    settings = ZO_SavedVars:NewAccountWide("GeurtsWoodlandHUDSavedVariables", 1, nil, defaults)
    -- The editor owns the whole table so existing layouts keep their own sizes and profiles.
    settings.geurtsyLayout = settings.geurtsyLayout or playerLayout.CopyDefault(DEFAULTS.geurtsyLayout)
    if settings.groupMemberSort == "leader" then settings.groupMemberSort = "eso" end
    if not settings.geurtsyQuickslotHeightDefaultMigrated then
        if settings.geurtsyQuickslotHeightPercent == 100 then
            settings.geurtsyQuickslotHeightPercent = DEFAULTS.geurtsyQuickslotHeightPercent
        elseif settings.geurtsyQuickslotHeightPercent == 150 then
            settings.geurtsyQuickslotHeightPercent = 190
        end
        settings.geurtsyQuickslotHeightDefaultMigrated = true
    end
    if not settings.geurtsyChatHeightDefaultMigrated then
        if settings.geurtsyChatHeightPercent == 100 then
            settings.geurtsyChatHeightPercent = DEFAULTS.geurtsyChatHeightPercent
        end
        settings.geurtsyChatHeightDefaultMigrated = true
    end
    if not settings.targetHealthReactionMigrated then
        settings.targetUseReactionHealthColor = DEFAULTS.targetUseReactionHealthColor
        settings.targetHealthReactionMigrated = true
    end
    playerLayout.MigrateSectionOrder()
    hud.questTracker.MigrateView(settings, DEFAULTS.questTrackerView)
    if settings.showCustomTravelConfirmation == nil then
        settings.showCustomTravelConfirmation = settings.showWayshrineQuestPicker
    end
    for key, previousKey in pairs(partyBuffSettings) do
        if settings[key] == nil then settings[key] = settings[previousKey] end
    end
    if not settings.interactionPlacement then
        if settings.showInteractionPanel == false then
            settings.interactionPlacement = "off"
        elseif settings.interactionStandalone then
            settings.interactionPlacement = "standalone"
        elseif settings.interactionOnAttributes then
            settings.interactionPlacement = "attributes"
        else
            settings.interactionPlacement = DEFAULTS.interactionPlacement
        end
        settings.showInteractionPanel, settings.interactionStandalone, settings.interactionOnAttributes = nil, nil, nil
    end
    -- Existing profiles used the party controls for companion visibility and health text.
    if settings.showCompanion == nil then settings.showCompanion = settings.showGroup end
    if settings.showCompanionPercent == nil then settings.showCompanionPercent = settings.groupPercent end
    if settings.showCompanionMaxHealth == nil then settings.showCompanionMaxHealth = settings.groupMax end
    if type(settings.playerSize) == "number" then
        local previousSize = Clamp(settings.playerSize, 100, 150)
        settings.playerWidth, settings.playerHeight = previousSize, previousSize
        settings.playerSize = nil
    end
    playerLayout.inCombat = IsUnitInCombat(PLAYER)
    CreateUI()
    groupActions.RegisterDialog()
    ApplySettings()
    RegisterSettings()
    SLASH_COMMANDS["/esobeast"] = OnSlashCommand
    SLASH_COMMANDS["/woodland"] = OnSlashCommand
    SecurePostHook(_G, "ZO_ActionBar_OnActionButtonDown", OnSkillPressed)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOT_ABILITY_USED, function(_, actionSlot)
        skillMotion.RememberCast(actionSlot)
        if IsInGamepadPreferredMode() then OnSkillPressed(actionSlot) end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOT_EFFECT_UPDATE, skillMotion.OnEffectUpdate)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOT_EFFECTS_CLEARED, function()
        skillMotion.ClearEffects()
        if ticking and playerLayout:AbilitiesVisible() then Refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, UpdateRunning)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_GAME_FOCUS_CHANGED, function(_, hasFocus)
        if not hasFocus then playerLayout:ReleaseFreeLookFov() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_GAME_CAMERA_UI_MODE_CHANGED, function()
        if IsGameCameraUIModeActive() then playerLayout:ReleaseFreeLookFov() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        playerLayout.inCombat = inCombat
        if playerLayout:IsMode() then
            playerLayout:SyncMode(true, inCombat)
        else
            nextDetailRefresh = 0
            UpdateRunning()
            if ticking then Refresh() end
        end
    end)
    for _, power in ipairs({POWER_HEALTH, POWER_MAGICKA, POWER_STAMINA, POWER_MOUNT}) do
        local namespace = ADDON .. "Power" .. power
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_POWER_UPDATE, alertResize.OnPowerUpdate)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG, PLAYER, REGISTER_FILTER_POWER_TYPE, power)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_RETICLE_TARGET_CHANGED, function()
        indicatorLayout.target:Refresh(GetFrameTimeSeconds(), true)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, function(_, changed)
        if changed and ticking and playerLayout:AbilitiesVisible() then Refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_MOUNTED_STATE_CHANGED, function()
        if ticking and playerLayout:IsMode() then Refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_SCREEN_RESIZED, function()
        if not playerLayout:IsMode() then return end
        groupLayout:AnchorWindow()
        nextDetailRefresh = 0
        if ticking then Refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, playerLayout.ResumeAfterTransition)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_DEACTIVATED, playerLayout.SuspendForTransition)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PREPARE_FOR_JUMP, playerLayout.SuspendForTransition)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_JUMP_FAILED, function()
        playerLayout.trace.Event("jump-failed")
        if IsPlayerActivated() then playerLayout.ResumeAfterTransition() end
    end)
    if IsPlayerActivated() then playerLayout.ResumeAfterTransition() end
end

for index = 1, QUICK_SLOTS do
    ZO_CreateStringId("SI_BINDING_NAME_" .. QUICKSLOT_BINDING_PREFIX .. index, "Select quickslot " .. index)
end
function playerLayout:RegisterShortcutNames()
    for _, shortcut in ipairs(self.hotkeys) do
        local name = shortcut.action and "Minimum FOV only (hold)" or shortcut.name
        ZO_CreateStringId("SI_BINDING_NAME_GEURTS_WOODLAND_" .. shortcut.id, name)
    end
end
playerLayout:RegisterShortcutNames()

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, OnLoaded)
