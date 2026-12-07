local ADDON = "GeurtsWoodlandHUD"
local DISPLAY_NAME = "Geurts ESO Beast UI"
local HUD_CLICK_SOUND = SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.DEFAULT_CLICK or "Click"
local questTracker = GeurtsWoodlandQuestTracker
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
local ACTIVE_SLOT_SIZE = 40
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
local GROUP_CARD_WIDTH, GROUP_CARD_HEIGHT = 216, 75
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
    enabled = true, geurtsyMode = false, lockHudLayout = false, autoArrangeHud = true, showPlayerName = false, showAttributes = true, showGroup = true, showBuffs = true,
    geurtsyTransitionMs = 360, geurtsyScale = 100,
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
    groupHealthAlertGrowth = 15, groupHealthAlertFlashSpeed = 100,
    groupHealthAlertColor = {r = 1, g = 0.31, b = 0.23},
    playerHealthAlerts = true, playerHealthAlertThreshold = 40,
    playerHealthAlertGrowth = 15, playerHealthAlertFlashSpeed = 100,
    playerHealthAlertColor = {r = 1, g = 0.31, b = 0.23},
    playerMagickaAlerts = true, playerMagickaAlertThreshold = 20,
    playerStaminaAlerts = true, playerStaminaAlertThreshold = 20,
    primaryStat = "magicka",
    showSkills = true, bothSkills = true, showQuickslots = true,
    interactionPlacement = "standalone", showCursorHotkey = false,
    showWayshrineQuestPicker = true, interactionOffsetX = 0, interactionOffsetY = 52,
    showLootLog = true, recordLoot = true, lootLogLimit = 100, lootLogEntries = {},
    recordLootItems = true, recordLootQuestItems = true, recordLootCurrency = true,
    recordLootPlayerXP = true, recordLootCompanionXP = true, recordLootLeads = true, recordLootCollectibles = true,
    lootLogPulse = true, lootLogHighlightSeconds = 12,
    lootHistoryFilter = "all", lootHistoryOrder = "newest", lootHistoryCharacterOnly = false,
    lootFollowNewRewards = false, showLootHistoryFilter = true, showLootIcons = true,
    showLootTooltips = true, showLootTooltipContext = true, showLootTooltipTimestamp = true,
    showQuickslotWheel = true, showActiveQuickslot = true, allowQuickslotDrag = true, lockQuickslotAssignments = false,
    highlightSelectedQuickslot = true, showEmptyQuickslotHint = true, quickslotLowCountWarning = 0,
    quickslotCounterPriority = "cooldown",
    quickslotPickerCategory = "all", lastQuickslotFilter = "all", focusQuickslotSearch = false,
    quickslotPickerScale = 100, quickslotPickerSort = "ascending", rememberQuickslotSearch = false, keepQuickslotPickerOpen = false,
    showPlayerShield = true, showXP = true, showXPProgress = true, showMountStamina = true, showGroupShield = true,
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
    showPerformanceMonitor = true, performanceMonitorExpanded = false,
    showIndicators = true, showUpkeepFood = true, showUpkeepGear = true, showUpkeepBackpack = true, showUpkeepBank = true,
    showTargetInfo = true,
    showFoodCountdown = true, foodExpiryWarningMinutes = 0, warnMissingFood = true, upkeepFoodTimerFormat = "clock",
    repairWarningPercent = 20, upkeepGearFormat = "theme",
    lowBagSpaceWarning = 0, lowBankSpaceWarning = 0, upkeepCapacityFormat = "used", showUpkeepDividers = true,
    showQuestTracker = true, hideStockQuestTracker = true, unlockQuestTracker = true,
    questTrackerScale = 100, questTrackerView = "focused", questTrackerSort = "journal", questTrackerPageLimit = 0,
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
    scale = 115, playerWidth = 150, playerHeight = 121, groupWidth = 150, groupHeight = 125, opacity = 100,
    playerBottom = 10, groupLeft = 21.65625, groupTop = 209.9375,
    playerSectionGap = 12, panelScales = {upkeep = 1.5126275548},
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
    widthRatio = 1, controls = {},
    interaction = GeurtsWoodlandInteractionPanel,
    lootLog = GeurtsWoodlandLootLog,
    panels = GeurtsWoodlandPanelLayout,
    mode = {progress = 0, target = 0, updateName = ADDON .. "GeurtsyMode"},
    transition = {updateName = ADDON .. "ResumeAfterLoading", settleMs = 600},
    hotkeys = {
        {id = "SETTINGS", name = "Open ESO Beast settings"},
        {id = "TOGGLE_MODE", name = "Toggle Geurtsy Mode", key = "geurtsyMode"},
        {id = "FREELOOK_FOV", name = "Minimum FreeLook FOV (hold)"},
        {id = "LOCK_LAYOUT", name = "Toggle HUD layout lock", key = "lockHudLayout"},
        {id = "LOOT_LOG", name = "Toggle Loot Log", key = "showLootLog"},
        {id = "QUEST_TRACKER", name = "Toggle Quest Tracker", key = "showQuestTracker"},
        {id = "UPKEEP", name = "Toggle Upkeep panel", key = "showIndicators"},
        {id = "MINIMAP", name = "Toggle minimap and world guides"},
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
    explorationHeight = 178, combatHeight = 110,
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
    chat = { originalAlpha = {}, originalInheritance = {}, buffers = {}, labelFonts = {} },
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
    if not frame or activePalette ~= THEMES.matrix then
        panel:SetCenterColor(unpack(center))
        panel:SetEdgeColor(unpack(edge))
        return
    end
    panel:SetCenterColor(0, 0, 0, 0)
    panel:SetEdgeColor(0, 0, 0, 0)
    for _, tile in ipairs(frame.fill) do tile:SetColor(unpack(center)) end
    for _, tile in ipairs(frame.edge) do tile:SetColor(edge[1], edge[2], edge[3], edge[4] * 0.76) end
end

function matrix.RoundPanel(panel, radius, bracketInset)
    -- The atlas has separate fill and outline masks with fixed-size corner slices.
    radius = radius or 8
    local points = {
        {TOPLEFT, TOPLEFT, TOPRIGHT, TOPRIGHT},
        {TOPLEFT, TOPLEFT, TOPRIGHT, TOPRIGHT},
        {BOTTOMLEFT, BOTTOMLEFT, BOTTOMRIGHT, BOTTOMRIGHT},
        {BOTTOMLEFT, BOTTOMLEFT, BOTTOMRIGHT, BOTTOMRIGHT},
    }
    local offsets, pixels = {0, radius, -radius, 0}, {8, 24, 40, 56}
    local frame = { fill = {}, edge = {} }
    matrix.frames[panel] = frame
    for _, layer in ipairs({{tiles = frame.fill, shift = 0}, {tiles = frame.edge, shift = 64}}) do
        for y = 1, 3 do
            for x = 1, 3 do
                if layer.shift == 0 or x ~= 2 or y ~= 2 then
                    local tile = matrix.Decoration(WM:CreateControl(nil, panel, CT_TEXTURE))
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

function matrix.UpdateChatPadding(container)
    local chat = matrix.chat
    local window = container.control
    local windowTop = window:GetTop()
    local tabTop = windowTop - 24
    for _, item in ipairs(container.windows or {}) do
        local tab = item.tab
        if tab and not tab:IsHidden() then tabTop = math.min(tabTop, tab:GetTop()) end
    end
    local sides, top, bottom = settings.chatSidePadding, windowTop - tabTop + settings.chatTopPadding,
        settings.chatBottomPadding
    if sides == chat.sides and top == chat.top and bottom == chat.bottom then return end
    chat.sides, chat.top, chat.bottom = sides, top, bottom

    chat.body:ClearAnchors()
    chat.body:SetAnchor(TOPLEFT, window, TOPLEFT, -sides, -top)
    chat.body:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, sides, bottom)
    -- Clamp the expanded frame to the screen without replacing the saved chat anchors.
    local leftInset, topInset, rightInset, bottomInset = unpack(chat.originalInsets)
    window:SetClampedToScreenInsets(math.min(leftInset, -sides), math.min(topInset, -top),
        math.max(rightInset, sides), math.max(bottomInset, bottom))
end

function matrix.UpdateChatOpacity(container)
    local chat = matrix.chat
    local maximum = settings.chatOpacity / 100
    local visibleFraction = math.max(0.22, 1 - settings.chatFadeAmount / 100)
    local minimum = maximum * visibleFraction
    if chat.minimumAlpha == minimum and chat.maximumAlpha == maximum and chat.contentAlpha == visibleFraction then return end
    chat.minimumAlpha, chat.maximumAlpha, chat.contentAlpha = minimum, maximum, visibleFraction
    for _, animation in ipairs(chat.animations) do
        animation:Stop()
        animation:SetMinMaxAlpha(minimum, maximum)
        animation:GetControl():SetAlpha(chat.focused and maximum or minimum)
    end
    container.fadeAnim = container.fadeAnim or ZO_AlphaAnimation:New(container.control)
    container.fadeAnim:Stop()
    container.fadeAnim:SetMinMaxAlpha(visibleFraction, 1)
    container.control:SetAlpha(chat.focused and 1 or visibleFraction)
end

function matrix.PlayChatFade(container, focused, delay)
    local chat = matrix.chat
    chat.focused = focused
    local method = focused and "FadeIn" or "FadeOut"
    container.fadeAnim:SetMinMaxAlpha(chat.contentAlpha, 1)
    container.fadeAnim[method](container.fadeAnim, delay, 350)
    for _, animation in ipairs(chat.animations) do animation[method](animation, delay, 350) end
end

function matrix.MakeChatPartInheritAlpha(control, latestNativeValue)
    if not control or not control.GetInheritsAlpha or not control.SetInheritAlpha then return end
    local original = matrix.chat.originalInheritance
    if latestNativeValue or original[control] == nil then original[control] = control:GetInheritsAlpha() end
    control:SetInheritAlpha(true)
end

function matrix.KeepChatInputVisible(entry)
    if entry.fadeAnim then entry.fadeAnim:Stop() end
    entry:GetControl():SetAlpha(1)
end

function matrix.RestoreChatBuffer(system, container, buffer, state)
    buffer:SetLineFade(state.fadeBegin, state.fadeDuration)
    buffer:SetLinesInheritAlpha(system.platformSettings.linesInheritAlpha)
    if state.fontSize then buffer:SetFont(container:GetChatFontFormatString(state.fontSize)) end
end

function matrix.UpdateChatText(system, container, forceFont)
    local chat = matrix.chat
    local fontEnabled = settings.showMatrixChatFont
    local chatSize = system:GetFontSizeFromSetting()
    local shownBuffers, shownLabels = {}, {}
    local function StyleLabel(label)
        if not label or not fontEnabled then return end
        shownLabels[label] = true
        if chat.labelFonts[label] then return end
        local size = label:GetFontSize()
        if size > 0 then
            chat.labelFonts[label] = label:GetFont()
            label:SetFont(string.format(matrix.font, size))
            chat.tabLayoutDirty = true
        end
    end

    for _, window in ipairs(container.windows or {}) do
        local buffer = window.buffer
        if buffer then
            shownBuffers[buffer] = true
            local state = chat.buffers[buffer]
            if not state then
                local fadeBegin, fadeDuration = buffer:GetLineFade()
                state = { fadeBegin = fadeBegin, fadeDuration = fadeDuration }
                chat.buffers[buffer] = state
                buffer:SetLineFade(0, 0)
                buffer:SetLinesInheritAlpha(true)
                buffer:ShowFadedLines()
            end
            local size = window.fontSize or chatSize
            if fontEnabled and (forceFont or state.fontSize ~= size) then
                state.fontSize = size
                buffer:SetFont(string.format(matrix.font, size))
            elseif not fontEnabled and state.fontSize then
                buffer:SetFont(container:GetChatFontFormatString(size))
                state.fontSize = nil
            end
        end
        if window.tab then StyleLabel(window.tab:GetNamedChild("Text")) end
    end
    for buffer, state in pairs(chat.buffers) do
        if not shownBuffers[buffer] then
            matrix.RestoreChatBuffer(system, container, buffer, state)
            chat.buffers[buffer] = nil
        end
    end
    StyleLabel(system.friendsLabel)
    StyleLabel(system.mailLabel)
    StyleLabel(system.notificationsLabel)
    for label, font in pairs(chat.labelFonts) do
        if not shownLabels[label] then
            label:SetFont(font)
            chat.labelFonts[label] = nil
            chat.tabLayoutDirty = true
        end
    end
    if chat.tabLayoutDirty and not container.isDragging and not container.resizing then
        container:PerformLayout()
        chat.tabLayoutDirty = false
    end

    if fontEnabled and (forceFont or chat.entryFontSize ~= chatSize) then
        chat.entryFontSize = chatSize
        system.textEntry:SetFont(string.format(matrix.font, chatSize))
    elseif not fontEnabled and chat.entryFontSize then
        system.textEntry:SetFont(system:GetTextEntryFontString(chatSize))
        chat.entryFontSize = nil
    end
end

function matrix.RestoreChatText(system, container)
    local chat = matrix.chat
    for buffer, state in pairs(chat.buffers) do
        matrix.RestoreChatBuffer(system, container, buffer, state)
        chat.buffers[buffer] = nil
    end
    local hadStyledLabels = next(chat.labelFonts) ~= nil
    for label, font in pairs(chat.labelFonts) do
        label:SetFont(font)
        chat.labelFonts[label] = nil
    end
    if hadStyledLabels then container:PerformLayout() end
    chat.tabLayoutDirty = false
    if chat.entryFontSize then
        system.textEntry:SetFont(system:GetTextEntryFontString(system:GetFontSizeFromSetting()))
        chat.entryFontSize = nil
    end
    for control, inherits in pairs(chat.originalInheritance) do
        control:SetInheritAlpha(inherits)
        chat.originalInheritance[control] = nil
    end
end

function matrix.CreateChatFrame(system, container, editBackdrop)
    local chat = matrix.chat
    local window = container.control
    chat.divider = window:GetNamedChild("Divider")
    chat.body = Backdrop(window, 1, 1, 0, 0, {0.016, 0.042, 0.031, 1}, {0.30, 0.70, 0.48, 1})
    chat.body:SetInheritAlpha(false)
    matrix.RoundPanel(chat.body)
    local panels = playerLayout.panels
    local target = {
        control = window,
        move = function(dx, dy)
            local x, y = window:GetLeft() - GuiRoot:GetLeft() + dx, window:GetTop() - GuiRoot:GetTop() + dy
            window:ClearAnchors()
            window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
            container:OnMoveStop()
        end,
        reset = function() system:ResetContainerPositionAndSize(container) end,
    }
    panels:EnableResize(target, "chat", function()
        matrix.ApplyChatScale(window)
    end)
    panels:Bind(chat.body, target)
    panels:AddCorners(chat.body)

    chat.input = Backdrop(editBackdrop, 1, 1, 0, 0, {0.022, 0.088, 0.056, 0.93}, {0.37, 0.79, 0.55, 0.92})
    chat.input:ClearAnchors()
    chat.input:SetAnchorFill(editBackdrop)
    chat.input:SetInheritAlpha(false)
    matrix.RoundPanel(chat.input, 5, false)
    chat.animations = {ZO_AlphaAnimation:New(chat.body), ZO_AlphaAnimation:New(chat.input)}

    SecurePostHook(container, "FadeIn", function(_, delay)
        if not chat.active then return end
        matrix.PlayChatFade(container, true, delay or 0)
    end)
    SecurePostHook(container, "FadeOut", function(_, delay)
        if not chat.active or container.fadeInReferences > 0 then return end
        if system:IsTextEntryOpen() then
            matrix.PlayChatFade(container, true, 0)
        else
            matrix.PlayChatFade(container, false, delay or 3000)
        end
    end)
    for _, event in ipairs({"FadeIn", "FadeOut"}) do
        SecurePostHook(system.textEntry, event, function(entry)
            if chat.active then matrix.KeepChatInputVisible(entry) end
        end)
    end
    SecurePostHook(system, "SetupNotifications", function()
        if not chat.active then return end
        matrix.MakeChatPartInheritAlpha(system.notificationsButton, true)
        matrix.MakeChatPartInheritAlpha(system.notificationsLabel, true)
    end)
    SecurePostHook(system, "SetFontSize", function()
        if chat.active then matrix.UpdateChatText(system, container, true) end
    end)

    chat.tabUnderline = matrix.Solid(chat.body, DL_CONTROLS, 0.40, 1, 0.64, 0.95)
    chat.tabUnderline:SetHidden(true)
    if chat.divider then
        local rule = matrix.Solid(chat.body, DL_CONTROLS, 0.27, 0.54, 0.38, 0.82)
        rule:SetAnchor(TOPLEFT, chat.divider, TOPLEFT, 0, 1)
        rule:SetAnchor(BOTTOMRIGHT, chat.divider, TOPRIGHT, 0, 2)
    end
end

function matrix.LockChatLayout(container, locked)
    local chat = matrix.chat
    local previous = chat.lockedContainer
    if previous and (not locked or previous ~= container) then
        previous.control:SetResizeHandleSize(chat.chatResizeHandle)
        playerLayout:AnchorPanelAt(previous.control, GuiRoot, nil, chat)
        chat.lockedContainer = nil
    end
    if not locked or not container or chat.lockedContainer == container then return end
    local window = container.control
    if not window or not window.SetResizeHandleSize then return end
    if container.isDragging then container:StopDraggingTab() end
    if container.resizing then window:StopMovingOrResizing() end
    chat.chatResizeHandle = window.GetResizeHandleSize and window:GetResizeHandleSize() or 16
    window:SetResizeHandleSize(0)
    chat.lockedContainer = container
    if not chat.hookedContainers then chat.hookedContainers = {} end
    if not chat.hookedContainers[container] then
        ZO_PreHook(container, "StartDraggingTab", function() return playerLayout:IsMode() end)
        chat.hookedContainers[container] = true
    end
end

function matrix.AnchorModeChat(system, container)
    if not ticking or not playerLayout:IsMode() or not container
        or system:IsMinimized() or container:IsMinimizingOrMaximizing() then return end
    local window, chat = container.control, matrix.chat
    local frame = chat.active and chat.container == container and chat.body or window
    if not window or not frame or frame:IsControlHidden() or frame:GetWidth() <= 0 then return end
    -- Align the outside of the styled frame, including its bottom and side padding.
    playerLayout:AnchorPanelAt(window, GuiRoot, {
        point = BOTTOMLEFT, x = window:GetLeft() - frame:GetLeft(), y = window:GetBottom() - frame:GetBottom(),
    }, chat)
end

function matrix.ApplyChatScale(window)
    if not window then return end
    local chat, panels = matrix.chat, playerLayout.panels
    local factor = (chat.active and panels:Scale("chat") or 1) * panels:ModeScale()
    if not chat.defaultScale and factor == 1 then return end
    local baseScale = chat.defaultScale or window:GetScale()
    local scale = baseScale * factor
    if window:GetScale() ~= scale then window:SetScale(scale) end
    chat.defaultScale = factor ~= 1 and baseScale or nil
end

function matrix.VisibleChatFrame()
    if ZO_ChatSystem_ShouldUseKeyboardChatSystem and not ZO_ChatSystem_ShouldUseKeyboardChatSystem() then return end
    local system = KEYBOARD_CHAT_SYSTEM
    local container = system and system.primaryContainer
    if not container or system:IsMinimized() then return end
    local chat = matrix.chat.active and matrix.chat.container == container and matrix.chat.body or container.control
    if chat and not chat:IsControlHidden() then return chat end
end

function matrix.UpdateChatFrame()
    local chat = matrix.chat
    local system = KEYBOARD_CHAT_SYSTEM
    local container = system and system.primaryContainer
    matrix.LockChatLayout(container, playerLayout:IsMode())
    local editBackdrop = system and system.textEntry and system.textEntry.editBg
    local keyboard = not ZO_ChatSystem_ShouldUseKeyboardChatSystem or ZO_ChatSystem_ShouldUseKeyboardChatSystem()
    local visible = settings.enabled and settings.showMatrixChat and activePalette == THEMES.matrix
        and keyboard and container and editBackdrop
    playerLayout.trace.Sample("matrix-chat", "visible", not not visible)
    if not visible then
        if not chat.active then
            matrix.ApplyChatScale(container and container.control)
            if keyboard then matrix.AnchorModeChat(system, container) end
            return
        end
        chat.active = false
        matrix.RestoreChatText(chat.system, chat.container)
        if chat.focused then chat.container:FadeIn(0) else chat.container:FadeOut(0) end
        local entry = chat.system.textEntry
        if chat.system:IsTextEntryOpen() then entry:FadeIn() else entry:FadeOut() end
        for control, alpha in pairs(chat.originalAlpha) do
            control:SetAlpha(alpha)
            chat.originalAlpha[control] = nil
        end
        chat.editBackdrop:SetCenterColor(unpack(chat.editCenter))
        chat.editBackdrop:SetEdgeColor(unpack(chat.editEdge))
        chat.window:SetClampedToScreenInsets(unpack(chat.originalInsets))
        for _, animation in ipairs(chat.animations) do animation:Stop() end
        chat.body:SetHidden(true)
        chat.input:SetHidden(true)
        matrix.ApplyChatScale(chat.window)
        if keyboard then matrix.AnchorModeChat(system, container) end
        return
    end

    if not chat.body then matrix.CreateChatFrame(system, container, editBackdrop) end
    if not chat.active then
        chat.system, chat.container = system, container
        chat.window = container.control
        chat.originalInsets = {chat.window:GetClampedToScreenInsets()}
        chat.sides, chat.top, chat.bottom = nil, nil, nil
        chat.minimumAlpha, chat.maximumAlpha = nil, nil
        chat.focused = container.fadeInReferences > 0 or system:IsTextEntryOpen() or container:IsMouseInside()
        chat.editBackdrop = editBackdrop
        chat.editCenter = {editBackdrop:GetCenterColor()}
        chat.editEdge = {editBackdrop:GetEdgeColor()}
        -- The native edit box is a child of this backdrop. Keep the control visible and mute only its artwork.
        editBackdrop:SetCenterColor(chat.editCenter[1], chat.editCenter[2], chat.editCenter[3], 0)
        editBackdrop:SetEdgeColor(chat.editEdge[1], chat.editEdge[2], chat.editEdge[3], 0)
        chat.body:SetHidden(false)
        chat.input:SetHidden(false)
        chat.active = true
        matrix.KeepChatInputVisible(system.textEntry)
        for _, key in ipairs({"friendsButton", "friendsLabel", "mailButton", "mailLabel",
            "notificationsButton", "notificationsLabel", "mailGlow", "notificationsGlow"}) do
            matrix.MakeChatPartInheritAlpha(system[key])
        end
    end
    matrix.ApplyChatScale(chat.window)
    matrix.UpdateChatPadding(container)
    matrix.AnchorModeChat(system, container)
    matrix.UpdateChatOpacity(container)
    matrix.UpdateChatText(system, container)

    local function MuteChrome(control)
        if control and chat.originalAlpha[control] == nil then
            chat.originalAlpha[control] = control:GetAlpha()
            control:SetAlpha(0)
        end
    end
    MuteChrome(container.backdrop)
    MuteChrome(chat.divider)
    MuteChrome(BUI_Chat_Edge)

    local selected = container.tabGroup and container.tabGroup:GetClickedButton()
    if selected and selected ~= chat.selectedTab then
        chat.tabUnderline:ClearAnchors()
        chat.tabUnderline:SetAnchor(TOPLEFT, selected, BOTTOMLEFT, 5, -3)
        chat.tabUnderline:SetAnchor(BOTTOMRIGHT, selected, BOTTOMRIGHT, -5, -1)
    end
    chat.selectedTab = selected
    chat.tabUnderline:SetHidden(not selected or selected:IsHidden())
end

function playerLayout:AttributePadding()
    if activePalette == THEMES.matrix then return matrix.resourcePaddingX, matrix.resourcePaddingY end
    return 6, 2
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

local function CreateHudButton(parent, width, height, x, y, onClick, style)
    local button = Control(parent, CT_BUTTON, width, height, x, y)
    button:SetMouseEnabled(true)
    button:SetClickSound(HUD_CLICK_SOUND)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
    local backdrop = Backdrop(button, width, height, 0, 0, COLORS.panel, style and style.border or COLORS.border)
    if style and style.rounded then
        matrix.RoundPanel(backdrop, 4, false)
    else
        local bevel = GeurtsSettingsMenu.BevelButton(button, ADDON, true)
        SetThemedColor(bevel, COLORS.bevel)
    end
    local label = Label(button, width, height, 0, 0, 11, style and style.text or COLORS.text, TEXT_ALIGN_CENTER, true, true)
    if style and style.stretch then
        backdrop:ClearAnchors()
        backdrop:SetAnchorFill(button)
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
    local expandedWidth, rowHeight = 246, 28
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
    local hide, hideLabel = CreateHudButton(panel, 44, 20, 0, 0, onHide, {rounded = true})
    AnchorControl(hide, TOPRIGHT, panel, -8, 4)
    hideLabel:SetText("Hide")
    local bind, bindLabel = CreateHudButton(panel, 54, 20, 0, 0, function()
        local layer, category, action = GetActionIndicesFromName(self.action)
        if not layer then return end
        if KEYBOARD_CHAT_SYSTEM and KEYBOARD_CHAT_SYSTEM:IsTextEntryOpen() then
            KEYBOARD_CHAT_SYSTEM:CloseTextEntry(true)
        end
        ZO_Dialogs_ShowDialog("BINDINGS", {
            layerIndex = layer, categoryIndex = category, actionIndex = action, bindingIndex = 1,
            localizedActionName = GetString(_G["SI_BINDING_NAME_" .. self.action]),
        })
    end, { rounded = true })
    AnchorControl(bind, TOPRIGHT, panel, -58, 4)
    bindLabel:SetText("Bind")

    local function RefreshBinding()
        local binding = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(
            self.action, KEYBIND_TEXT_OPTIONS_FULL_NAME)
        local isBound = binding ~= nil and binding ~= ""
        hotkey:SetHidden(not isBound)
        bind:SetHidden(isBound)
        hint:SetHidden(isBound)
        if isBound then
            local width = math.ceil(hotkey:GetStringWidth(binding)) + 4
            hotkey:SetWidth(width)
            hotkey:SetText(binding)
            panel:SetDimensions(math.max(158, 149 + width), rowHeight)
        else
            local chatKey = ZO_Keybindings_GetHighestPriorityBindingStringFromAction("START_CHAT_ENTER")
            if chatKey and GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_RETURN_CURSOR_ON_CHAT_FOCUS) then
                hint:SetText("Press " .. chatKey .. " to free the cursor,\nthen click Bind.")
            else
                hint:SetText("To bind without a cursor,\nopen Esc > Controls.")
            end
            panel:SetDimensions(expandedWidth, rowHeight + 36)
        end
    end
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

local function CreateMeter(parent, width, height, x, y, matrixStyle, matrixHeight)
    local frame = CreateCapsule(parent, width, height, x, y)
    local fill = CreateCapsule(frame.control, width - 2, height - 2, 1, 1, true)
    fill.track = frame
    fill.maxWidth = width - 2
    local bounds = controlLayout[fill.control]
    fill.widthRatio = bounds and bounds.layout.widthRatio or 1
    if matrixStyle then
        local flat = { gradient = matrixStyle == "gradient" }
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
    local bounds = controlLayout[meter.control]
    local widthRatio = bounds and bounds.layout.widthRatio or 1
    if widthRatio ~= meter.widthRatio then
        SetCapsuleWidth(meter.track, (meter.maxWidth + 2) * widthRatio)
        meter.widthRatio = widthRatio
    end
    local flat = meter.flat
    if flat then
        local isMatrix = activePalette == THEMES.matrix
        flat.track:SetHidden(not isMatrix)
        meter.track.left:SetHidden(isMatrix)
        meter.track.middle:SetHidden(isMatrix)
        meter.track.right:SetHidden(isMatrix)
        if isMatrix then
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
    local height = primary and 42 or 26
    local control = Control(parent, CT_CONTROL, width, height, x, y)
    local title = Label(control, width - 44, 16, 0, 0, primary and 14 or 12, COLORS.text, nil, true, true)
    if color then
        matrix.resourceTitles[title] = color
        if activePalette == THEMES.matrix then title:SetColor(unpack(ThemeColor(color))) end
    end
    matrix.Caption(title, name, shortName)
    return {
        control = control,
        title = title,
        value = Label(control, 52, 16, width - 52, 0, primary and 13 or 12, COLORS.text, TEXT_ALIGN_RIGHT, false, true),
        meter = CreateMeter(control, width, primary and 11 or 5, 0, 17, "gradient", not primary and 8 or nil),
        detail = primary and Label(control, width, 14, 0, 28, 11, COLORS.muted, TEXT_ALIGN_RIGHT),
    }
end

function playerLayout.ResizeMeter(meter, width)
    meter.maxWidth = width - 2
    local fillBounds = controlLayout[meter.control]
    if fillBounds then fillBounds.width = meter.maxWidth end
    local trackBounds = controlLayout[meter.track.control]
    if trackBounds then
        trackBounds.width = width
        width = width * trackBounds.layout.widthRatio
    end
    SetCapsuleWidth(meter.track, width)
end

local function ResizeResource(resource, width)
    SetLayoutWidth(resource.control, width)
    SetLayoutWidth(resource.title, width - 44)
    SetLayoutX(resource.value, width - 52)
    if resource.detail then SetLayoutWidth(resource.detail, width) end
    playerLayout.ResizeMeter(resource.meter, width)
end

local function ResizeAttributeLayout(view, progress, skillWidth, skillHeight)
    local healthWidth = HealthSectionWidth()
    local layoutWidth = ResourceLayoutWidth(healthWidth)
    local health, stamina = view.primary[2], view.primary[3]
    if controlLayout[health.control].width ~= healthWidth then
        ResizeResource(health, healthWidth)
        ResizeResource(view.shield, healthWidth)
        SetLayoutX(view.mount.control, RESOURCE_SIDE_WIDTH + healthWidth + 2 * RESOURCE_GAP)
    end
    local paddingX, paddingY = playerLayout:AttributePadding()
    local staminaX, staminaY = RESOURCE_SIDE_WIDTH + healthWidth + 2 * RESOURCE_GAP, 0
    local xpX, xpY = 0, 42
    if progress then
        local mix = playerLayout.mode.Mix
        local explorationWidth = skillWidth - 2 * paddingX
        local contentX = (explorationWidth - 2 * RESOURCE_SIDE_WIDTH - RESOURCE_GAP) / 2
        local contentY = (skillHeight - 2 * paddingY - view.xp.control:GetHeight()) / 2
        layoutWidth = mix(explorationWidth, layoutWidth, progress)
        staminaX, staminaY = mix(contentX, staminaX, progress), mix(contentY, staminaY, progress)
        xpX, xpY = mix(contentX + RESOURCE_SIDE_WIDTH + RESOURCE_GAP, xpX, progress), mix(contentY, xpY, progress)
    end
    local staminaBounds = controlLayout[stamina.control]
    if staminaBounds.x ~= staminaX or staminaBounds.y ~= staminaY then
        AnchorControl(stamina.control, TOPLEFT, view.card, staminaX, staminaY)
    end
    local xpBounds = controlLayout[view.xp.control]
    if xpBounds.x ~= xpX or xpBounds.y ~= xpY then
        AnchorControl(view.xp.control, TOPLEFT, view.card, xpX, xpY)
    end
    if controlLayout[view.control].width ~= layoutWidth then
        SetLayoutWidth(view.control, layoutWidth)
        SetLayoutWidth(view.card, layoutWidth)
    end
    local backgroundWidth = layoutWidth + 2 * paddingX
    local backgroundBounds = controlLayout[view.background]
    if backgroundBounds.width ~= backgroundWidth then SetLayoutWidth(view.background, backgroundWidth) end
    if backgroundBounds.x ~= -paddingX or backgroundBounds.y ~= -paddingY then
        AnchorControl(view.background, TOPLEFT, view.card, -paddingX, -paddingY)
    end
    local xpProgressY = activePalette == THEMES.matrix and 27 or 23
    if controlLayout[view.xp.progress].y ~= xpProgressY then
        AnchorControl(view.xp.progress, TOPLEFT, view.xp.control, 0, xpProgressY)
    end
    return layoutWidth
end

local function CreateAttributePanel(parent)
    local healthWidth = HealthSectionWidth()
    local width = ResourceLayoutWidth(healthWidth)
    local control = Control(parent, CT_CONTROL, width, RESOURCE_PANEL_HEIGHT, 0, 0)
    local card = Control(control, CT_CONTROL, width, RESOURCE_PANEL_HEIGHT, 0, 0)
    AnchorControl(card, TOP, control, 0, 0)
    local paddingX, paddingY = playerLayout:AttributePadding()
    local background = Backdrop(card, width + 2 * paddingX, RESOURCE_PANEL_HEIGHT + 2 * paddingY,
        -paddingX, -paddingY, COLORS.panel, COLORS.border)
    matrix.RoundPanel(background)
    local healthX = RESOURCE_SIDE_WIDTH + RESOURCE_GAP
    local staminaX = healthX + healthWidth + RESOURCE_GAP
    local magicka = CreateResource(card, "Magicka", 0, 0, RESOURCE_SIDE_WIDTH, true, COLORS.magicka)
    local health = CreateResource(card, "Health", healthX, 0, healthWidth, true, COLORS.green)
    local stamina = CreateResource(card, "Stamina", staminaX, 0, RESOURCE_SIDE_WIDTH, true, COLORS.stamina)
    for _, resource in ipairs({magicka, health}) do
        local line = matrix.Decoration(matrix.Solid(resource.control, DL_BACKGROUND, 0.17, 0.36, 0.24, 1))
        line:SetDimensions(1, 29)
        line:SetAnchor(TOPLEFT, resource.control, TOPRIGHT, 3, 0)
    end
    magicka.power, magicka.color = POWER_MAGICKA, COLORS.magicka
    health.power = POWER_HEALTH
    stamina.power, stamina.color = POWER_STAMINA, COLORS.stamina
    local xp = CreateResource(card, "XP", 0, 42, RESOURCE_SIDE_WIDTH, false)
    xp.control:SetHeight(40)
    xp.progress = Label(xp.control, RESOURCE_SIDE_WIDTH, 15, 0, 23, 11, COLORS.muted, TEXT_ALIGN_RIGHT, false, true)
    return {
        control = control, card = card, background = background, primary = { magicka, health, stamina },
        xp = xp, alertScale = 1, alertHeight = RESOURCE_PANEL_HEIGHT,
        shield = CreateResource(card, "Shield", healthX, 42, healthWidth, false),
        mount = CreateResource(card, "Mount Stamina", staminaX, 42, RESOURCE_SIDE_WIDTH, false, nil, "MOUNT"),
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

local function ReadEquipmentCondition()
    local lowest
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local condition = GetItemCondition(BAG_WORN, slot)
            lowest = math.min(lowest or 100, condition)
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

local function UpdateIndicators(foodName, foodTime)
    local visible = playerLayout:UpkeepVisible()
    indicators.control:SetHidden(not visible or playerLayout:IsMode() and playerLayout.mode.progress == 1)
    if not visible then return end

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
    local function Position(control, point, x, y)
        AnchorControl(control, point, panel, x, y * heightScale)
    end
    local isMatrix = activePalette == THEMES.matrix
    local showShortcuts, showReload = settings.showInventoryShortcuts, settings.showReloadButton
    local buttons = indicators.buttons
    local shortcutCount = 0
    for _, shortcut in ipairs(buttons.shortcuts) do
        if showShortcuts and settings[shortcut.key] then shortcutCount = shortcutCount + 1 end
    end
    local showButtons = shortcutCount > 0 or showReload
    local paddingX = isMatrix and indicatorLayout.matrixPaddingX or 0
    local paddingY = isMatrix and indicatorLayout.matrixPaddingY or 0
    local inset, contentWidth = indicatorLayout.inset, indicatorLayout.width
    local width = contentWidth + 2 * paddingX
    local y = 5
    local function PositionReadout(readout, enabled, titleX, valueX, rightX)
        readout.title:SetHidden(not enabled)
        readout.value:SetHidden(not enabled)
        if enabled then
            Position(readout.title, TOPLEFT, titleX + paddingX, y + paddingY)
            Position(readout.value, TOPLEFT, valueX + paddingX, y + paddingY)
            readout.title:SetDimensions(valueX - titleX - 2, 17 * heightScale)
            readout.value:SetDimensions(rightX - valueX, 17 * heightScale)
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
    local showBag, showBank = settings.showUpkeepBackpack, settings.showUpkeepBank
    local showSummary = settings.showUpkeepGear or showBag or showBank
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
    local height = y + 2 * paddingY + (showButtons and 25 or 0) + (not isMatrix and 1 or 0)
    indicators.width = width
    panel:SetDimensions(width, height * heightScale)
    indicators.background:SetDimensions(width, height * heightScale)

    local shortcutWidth = shortcutCount * buttons.width + math.max(0, shortcutCount - 1) * buttons.gap
    local reloadGap = shortcutCount > 0 and showReload and buttons.reloadGap or 0
    local rowWidth = shortcutWidth + reloadGap + (showReload and buttons.reloadWidth or 0)
    local left = (width - rowWidth) / 2
    local x = left
    y = y + paddingY
    for _, shortcut in ipairs(buttons.shortcuts) do
        local visible = showShortcuts and settings[shortcut.key]
        shortcut.control:SetHidden(not visible)
        if visible then
            shortcut.control:SetHeight(buttons.height * heightScale)
            Position(shortcut.control, TOPLEFT, x, y)
            x = x + buttons.width + buttons.gap
        end
    end
    buttons.reload:SetHidden(not showReload)
    buttons.reload:SetHeight(buttons.height * heightScale)
    Position(buttons.reload, TOPLEFT, left + shortcutWidth + reloadGap, y)
end

local function AnchorIndicators()
    local panel = indicators.control
    local scale = playerLayout.panels:Scale("upkeep") * playerLayout.panels:ModeScale()
    if panel:GetScale() ~= scale then
        panel:SetScale(scale)
        indicatorLayout.target:ApplyLayout()
    end
    local compass = matrix.compass
    if playerLayout:IsMode() then
        local reference = compass.active and compass.panel or compass.available and ZO_CompassFrame
        if reference then
            playerLayout:AnchorPanelAt(panel, reference, {point = TOP, relativePoint = BOTTOM, x = 0, y = playerLayout.panels:PanelGap()})
        else
            playerLayout:AnchorPanelAt(panel, root, compass.modePosition)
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
        position.y = compass.active and frame:GetTop() - compass.panel:GetTop() or 0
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

function matrix.UpdateCompass(refreshLayout)
    local compass = matrix.compass
    local native = ZO_Compass
    local available = not not (ticking and native and ZO_CompassFrame
        and not native:IsControlHidden() and not ZO_CompassFrame:IsControlHidden()
        and not (COMPASS_FRAME and COMPASS_FRAME:GetBossBarActive()))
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

function indicatorLayout.SelectInventoryFilter(filter)
    local backpack = PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
    INVENTORY_MENU_BAR.modeBar:SelectFragment(SI_INVENTORY_MODE_ITEMS)
    if backpack.currentContext == "playerInventoryTextSearch" and backpack.searchBox:GetText() ~= "" then
        backpack.searchBox:SetText("")
    end
    ZO_MenuBar_SelectDescriptor(backpack.filterBar, ITEM_TYPE_DISPLAY_CATEGORY_CONSUMABLE, true)
    ZO_MenuBar_SelectDescriptor(backpack.subFilterBar, filter, true)
end

function indicatorLayout.OnInventoryState(_, state)
    if state == SCENE_SHOWN then
        local request = indicatorLayout.inventoryRequest
        indicatorLayout.inventoryRequest = nil
        if request and GetFrameTimeSeconds() <= request.expires then
            indicatorLayout.SelectInventoryFilter(request.filter)
        end
    elseif state == SCENE_HIDDEN then
        indicatorLayout.inventoryRequest = nil
    end
end

function indicatorLayout.OpenInventory(filter)
    playerLayout.trace.Event("inventory-shortcut", filter)
    local scene = SCENE_MANAGER:GetScene("inventory")
    if not scene or not MAIN_MENU_KEYBOARD or not PLAYER_INVENTORY or not INVENTORY_MENU_BAR then return end
    local state = scene:GetState()
    if state == SCENE_SHOWN then
        indicatorLayout.SelectInventoryFilter(filter)
        return
    end
    if not indicatorLayout.watchingInventory then
        scene:RegisterCallback("StateChange", indicatorLayout.OnInventoryState)
        indicatorLayout.watchingInventory = true
    end
    indicatorLayout.inventoryRequest = { filter = filter, expires = GetFrameTimeSeconds() + 5 }
    if state ~= SCENE_SHOWING then MAIN_MENU_KEYBOARD:ShowScene("inventory") end
end

function playerLayout:CreatePerformanceMonitor()
    local width, height, detailHeight = 248, 30, 84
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
    local divider = matrix.Decoration(matrix.Solid(panel, DL_BACKGROUND, 0.17, 0.36, 0.24, 1))
    divider:SetDimensions(1, 14)
    AnchorControl(divider, TOPLEFT, panel, 91, 8)

    local details = Control(panel, CT_CONTROL, width, detailHeight, 0, height)
    local monitor = {
        control = panel,
        fps = Label(panel, 42, height, 42, 0, 14, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
        ping = Label(panel, 68, height, 134, 0, 14, COLORS.text, TEXT_ALIGN_RIGHT, true, true),
        details = details, collapsedHeight = height, expandedHeight = height + detailHeight,
        history = {}, bars = {}, graphHeight = 38, maxFrameMs = 50,
    }
    self.performanceMonitor = monitor

    local toggle, toggleLabel = CreateHudButton(panel, 22, 18, width - 34, 6, function()
        if self:IsMode() then return end
        settings.performanceMonitorExpanded = not settings.performanceMonitorExpanded
        self:ApplyPerformanceMonitorExpansion()
        self.panels:Arrange()
    end, {rounded = true, text = COLORS.gold})
    monitor.toggle, monitor.toggleLabel = toggle, toggleLabel
    toggle:SetHandler("OnMouseEnter", function(control)
        local hint = settings.performanceMonitorExpanded and "Hide performance history" or "Show 30-second performance history"
        ZO_Tooltips_ShowTextTooltip(control, BOTTOM, hint)
    end)
    toggle:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
    toggle:SetHandler("OnEffectivelyHidden", ZO_Tooltips_HideTextTooltip)

    local rule = matrix.Solid(details, DL_BACKGROUND, 0.17, 0.36, 0.24, 1)
    rule:SetDimensions(width - 28, 1)
    AnchorControl(rule, TOPLEFT, details, 14, 0)
    matrix.Caption(Label(details, 142, 16, 14, 4, 12, COLORS.gold, nil, true, true), "Frame time")
    Label(details, 42, 16, width - 56, 4, 11, COLORS.muted, TEXT_ALIGN_RIGHT, false, true):SetText("30 s")

    local bucketCount, barStep = 60, 3 -- One column per half-second over 30 seconds.
    local graphWidth = bucketCount * barStep
    local graph = Backdrop(details, graphWidth, monitor.graphHeight, 14, 24, COLORS.counterBackground, COLORS.border)
    local guideY = monitor.graphHeight * (1 - (1000 / 60) / monitor.maxFrameMs)
    local guide = matrix.Solid(graph, DL_BACKGROUND, 0.28, 0.48, 0.35, 0.65)
    guide:SetDimensions(graphWidth, 1)
    AnchorControl(guide, TOPLEFT, graph, 0, guideY)
    Label(details, 40, 13, 200, 18, 10, COLORS.muted, nil, false, true):SetText("50+ ms")
    Label(details, 40, 13, 200, 18 + guideY, 10, COLORS.muted, nil, false, true):SetText("16.7")
    for index = 1, bucketCount do
        local bar = matrix.Solid(graph, DL_CONTROLS, 0, 0, 0, 0)
        bar:SetWidth(barStep - 1)
        bar:SetAnchor(BOTTOMLEFT, graph, BOTTOMLEFT, (index - 1) * barStep, 0)
        bar:SetHidden(true)
        monitor.bars[index] = bar
        monitor.history[index] = {frameMs = 0, ping = 0}
    end
    matrix.Caption(Label(details, 110, 16, 14, 65, 12, COLORS.gold, nil, true, true), "Peak ping")
    monitor.peakPing = Label(details, 78, 16, width - 92, 65, 13, COLORS.text, TEXT_ALIGN_RIGHT, true, true)
    self:ApplyPerformanceMonitorExpansion()

    panel:SetHandler("OnUpdate", function(_, now) self:SamplePerformanceFrame(now) end)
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
    for index, bar in ipairs(monitor.bars) do
        local columnBucket = bucket - #history + index
        local sample = history[columnBucket % #history + 1]
        local frameMs = sample.bucket == columnBucket and sample.frameMs or 0
        bar:SetHidden(frameMs <= 0)
        if frameMs > 0 then
            bar:SetHeight(math.max(1, math.min(frameMs / monitor.maxFrameMs, 1) * monitor.graphHeight))
            local color = frameMs >= monitor.maxFrameMs and COLORS.red or frameMs >= 1000 / 30 and COLORS.yellow or COLORS.green
            bar:SetCenterColor(unpack(ThemeColor(color)))
        end
        if sample.bucket == columnBucket then peak = math.max(peak, sample.ping) end
    end
    monitor.peakPing:SetText(peak > 0 and string.format("%.0f ms", peak) or "--")
    monitor.lastDrawnBucket = bucket
end

function playerLayout:SamplePerformanceFrame(now)
    local monitor = self.performanceMonitor
    local bucket = math.floor(now * 2)
    if monitor.hasPreviousFrame then
        local sample = self:GetPerformanceSample(bucket)
        sample.frameMs = math.max(sample.frameMs, GetFrameDeltaTimeSeconds() * 1000)
    end
    monitor.hasPreviousFrame = true
    if not monitor.details:IsHidden() and monitor.lastDrawnBucket ~= bucket then
        self:DrawPerformanceHistory(bucket)
    end
end

function playerLayout:ApplyPerformanceMonitorExpansion()
    local monitor = self.performanceMonitor
    local mode = self:IsMode()
    local expanded = mode or settings.performanceMonitorExpanded
    monitor.control:SetHeight(expanded and monitor.expandedHeight or monitor.collapsedHeight)
    monitor.details:SetHidden(not expanded)
    monitor.toggle:SetHidden(mode)
    monitor.toggleLabel:SetText(expanded and "-" or "+")
    if expanded then self:DrawPerformanceHistory(math.floor(GetFrameTimeSeconds() * 2)) end
end

function playerLayout:PositionPerformanceMonitor()
    local panel = self.performanceMonitor.control
    local position = settings.performanceMonitorPosition
    panel:SetScale(self.panels:Scale("performanceMonitor") * self.panels:ModeScale())
    if self:IsMode() then
        AnchorControl(panel, TOPLEFT, root, 0, 0)
    else
        AnchorControl(panel, TOPLEFT, root, position and position.x or 16, position and position.y or 24)
    end
end

function playerLayout:UpdatePerformanceMonitor()
    local monitor = self.performanceMonitor
    if monitor.control:IsHidden() then return end
    local fps, ping = GetFramerate(), GetLatency()
    monitor.fps:SetText(fps and fps > 0 and string.format("%.0f", fps) or "--")
    monitor.ping:SetText(ping and ping > 0 and string.format("%.0f ms", ping) or "--")
    if ping and ping > 0 then
        local sample = self:GetPerformanceSample(math.floor(GetFrameTimeSeconds() * 2))
        sample.ping = math.max(sample.ping, ping)
    end
end

local function CreateIndicators()
    local width = indicatorLayout.width
    local panel = Control(root, CT_CONTROL, width, 1, 0, 0)
    local background = Backdrop(panel, width, 1, 0, 0, COLORS.panel, COLORS.border)
    matrix.RoundPanel(background)
    panel:SetClampedToScreen(true)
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
        { text = "Eat", filter = ITEM_TYPE_DISPLAY_CATEGORY_FOOD, key = "showEatShortcut" },
        { text = "Drink", filter = ITEM_TYPE_DISPLAY_CATEGORY_DRINK, key = "showDrinkShortcut" },
        { text = "Repair", filter = ITEM_TYPE_DISPLAY_CATEGORY_REPAIR_ITEM, key = "showRepairShortcut" },
    }) do
        local filter = shortcut.filter
        local button, label = CreateHudButton(panel, buttonWidth, buttonHeight, 0, 65, function()
            indicatorLayout.OpenInventory(filter)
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
    indicators.buttons = {
        shortcuts = shortcuts, reload = reload, width = buttonWidth, height = buttonHeight, gap = buttonGap,
        reloadWidth = reloadWidth, reloadGap = reloadGap,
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
    if not showTooltip or not slot.frame.tooltip then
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
        if ZO_ItemTooltip_ClearCondition then ZO_ItemTooltip_ClearCondition(tooltip) end
        if ZO_ItemTooltip_ClearCharges then ZO_ItemTooltip_ClearCharges(tooltip) end
    elseif skillTooltip then
        actionData:SetKeyboardTooltip(tooltip)
    elseif actionTooltip then
        tooltip:SetAction(slot.actionSlot, slot.category)
    else
        AddTooltipLine(tooltip, slot.frame.tooltip, true)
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
    local bevel = GeurtsSettingsMenu.BevelButton(art, ADDON)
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
        slot.tooltipSetting = targetDebuffs and "showTargetInfo" or (isPlayerStrip and "buffTooltips" or "groupBuffTooltips")
        slot.stacks = Label(slot.frame, size - 5, 10, 2, 1, 9, COLORS.gold, TEXT_ALIGN_LEFT, true)
        slot.frame:SetHidden(true)
        slots[index] = slot
    end
    return { control = control, slots = slots, columns = columns, size = size, width = width, height = 0,
        effects = {}, targetDebuffs = targetDebuffs }
end

local function BuffOrder(left, right)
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
        if settings.showPlayerBeneficialBuffs then
            for _, index in ipairs({GetUnitActiveMundusStoneBuffIndices(unit)}) do mundus[index] = true end
        end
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
                hasESOPlus = hasESOPlus or isESOPlus
                if isRecall then recallIndex = count end
            end
        end
    end

    if isPlayerStrip then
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
            if left.ends == right.ends then return BuffOrder(left, right) end
            return left.ends < right.ends
        end)
    elseif order == "name" then
        for _, effect in ipairs(effects) do effect.sortName = zo_strlower(effect.name) end
        table.sort(effects, function(left, right)
            if left.sortName == right.sortName then return BuffOrder(left, right) end
            return left.sortName < right.sortName
        end)
    else
        table.sort(effects, BuffOrder)
    end
    return count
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
    if targetDebuffs then showTimers, showStacks = true, true end
    local shown = math.min(count, limit, #strip.slots)
    local step = strip.size + BUFF_GAP
    local height = shown > 0 and math.ceil(shown / columns) * step - BUFF_GAP or 0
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
            local row = math.floor((index - 1) / columns)
            local inRow = math.min(columns, shown - row * columns)
            local freeWidth = strip.width - inRow * step + BUFF_GAP
            local firstX = alignment == "right" and freeWidth or (alignment == "center" and freeWidth / 2 or 0)
            AnchorControl(slot.cell, TOPLEFT, strip.control, firstX + ((index - 1) % columns) * step, row * step)
            local overflow = showOverflow and index == shown and count > shown or false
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
    for index, slot in ipairs(row.slots) do
        if index == SKILL_SLOTS then x = x + SKILL_SLOT_GAP end
        local scale = controlLayout[slot.frame].motionScale or 1
        local xPadding = math.max(0, size * (squareScale * scale / widthRatio - 1) / 2)
        AnchorControl(slot.cell, TOPLEFT, row.control, x + xPadding, yPadding)
        AnchorControl(slot.key, TOPLEFT, row.control, x + xPadding - 2, size + 2 * yPadding)
        x = x + size + 2 * xPadding + gap
    end
    row.width = x - gap
    row.height = size + row.keyHeight + 2 * yPadding
    SetLayoutWidth(row.control, row.width)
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
    SetThemedColor(GeurtsSettingsMenu.BevelButton(art, ADDON), COLORS.bevel)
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
    if source and GetSlotBoundId(source.slot, source.category) == state.actionId then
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
        bar = bar, duration = state.duration, icon = GetSlotTexture(actionSlot, category),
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

function GeurtsWoodlandHUD_SelectQuickslot(index)
    if not ticking or not (settings.showQuickslots or playerLayout:IsMode())
        or not IsSlotUsed(index, QUICKSLOT_CATEGORY) then return end
    if GetCurrentQuickslot() ~= index then SetCurrentQuickslot(index) end
end

local function CreateQuickslots(parent)
    local smallSize, activeSize, gap = 34, 48, 4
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
                GeurtsWoodlandQuickslotPicker:Open(wheelSlot, QUICKSLOT_BINDING_PREFIX .. wheelSlot)
            elseif button == MOUSE_BUTTON_INDEX_LEFT then
                GeurtsWoodlandHUD_SelectQuickslot(wheelSlot)
            end
        end)
        slots[index] = slot
    end
    GeurtsWoodlandQuickslotDrag:Attach(control, slots, function()
        CloseHoveredTooltip()
        hoveredSlot = nil
        GeurtsWoodlandQuickslotPicker:Close()
    end, function() return not settings.lockQuickslotAssignments and settings.allowQuickslotDrag end)
    local active = CreateIcon(control, activeSize, quickWidth + QUICK_GAP, 0, COLORS.gold)
    active.tooltipSetting = "quickslotTooltips"
    active.key = Label(active.frame, activeSize - 5, 17, 3, 1, 14, COLORS.text, nil, true, true)
    active.frame.geurtsHandlesRightClick = true
    active.frame:SetHandler("OnMouseUp", function(_, button, upInside)
        local wheelSlot = GetCurrentQuickslot()
        if not settings.lockQuickslotAssignments and upInside and wheelSlot and wheelSlot > 0 and (button == MOUSE_BUTTON_INDEX_RIGHT or
            (button == MOUSE_BUTTON_INDEX_LEFT and not IsSlotUsed(wheelSlot, QUICKSLOT_CATEGORY))) then
            CloseHoveredTooltip()
            hoveredSlot = nil
            GeurtsWoodlandQuickslotPicker:Open(wheelSlot, QUICKSLOT_BINDING_PREFIX .. wheelSlot)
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
        local binding, full = GeurtsWoodlandQuickslotPicker:GetTileBinding(QUICKSLOT_BINDING_PREFIX .. wheelSlot)
        if not binding and banditsBindings[index] then
            binding, full = GeurtsWoodlandQuickslotPicker:GetTileBinding("BUI_QUICKSLOT_" .. index)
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

local function ReadShield(unit)
    return GetUnitAttributeVisualizerEffectInfo(unit, ATTRIBUTE_VISUAL_POWER_SHIELDING,
        STAT_MITIGATION, ATTRIBUTE_HEALTH, POWER_HEALTH) or 0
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
    local showProgress = mode or settings.showXPProgress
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
        SetLayoutWidth(title, RESOURCE_SIDE_WIDTH - (mounted and 32 or 44))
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
        resource.value:SetText(NumberText(current))
        local detail = ""
        if settings.attributeMax then detail = "Max " .. NumberText(maximum) end
        if settings.attributePercent then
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
        view.xp.progress:SetHidden(not showProgress)
        view.xp.progress:SetText(hasGoal and (NumberText(experience) .. " / " .. NumberText(maximum)) or "")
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
    if showXP and showProgress then
        height = RESOURCE_PANEL_HEIGHT + (activePalette == THEMES.matrix and 5 or 0)
    elseif showShield or showXP or showMount then
        height = activePalette == THEMES.matrix and 71 or 68
    end
    return height, healthRatio, magickaRatio, staminaRatio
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
    action.button, action.label = CreateHudButton(details, 84, 18, 116, 14, function()
        groupActions.Activate(action)
    end)
    action.button:SetHidden(true)

    local travelLabel
    action.travelButton, travelLabel = CreateHudButton(details, 58, 18, 142, 14, function()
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

    local roleWidth = mode and 112 or 200
    if travelTarget then
        local travelX = mode and 54 or 142
        AnchorControl(action.travelButton, TOPLEFT, row.details, travelX, 14)
        roleWidth = travelX - 4
    end
    SetLayoutWidth(row.roleName, roleWidth)
end

function groupLayout.ShieldSpace()
    return settings.showGroupShield and 22 or 0
end

function groupLayout.CardHeight(action)
    if action and playerLayout:IsMode() then
        return playerLayout.mode.Mix(groupLayout.explorationHeight, groupLayout.combatHeight, playerLayout.mode.progress)
    end
    local showRoleRow = settings.showGroupRoles or action and (action.mode or action.travelTarget)
    return GROUP_CARD_HEIGHT + groupLayout.ShieldSpace() + (showRoleRow and 16 or 0)
end

function groupLayout.PositionBuffStrip(strip, card, below)
    if strip.height == 0 then return 0 end
    local y = below or 22
    if controlLayout[strip.control].y ~= y then AnchorControl(strip.control, TOPLEFT, card, 8, y) end
    return below and strip.height + 6 or 0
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

function groupLayout.CreateCombatMeters(card)
    local control = Control(card, CT_CONTROL, 200, 47, 8, 58)
    local shield = CreateMeter(control, 200, 10, 0, 37, "gradient")
    shield.flat.track:SetCenterColor(0.14, 0.22, 0.32, 1)
    local healthTitle = Label(control, 70, 13, 0, 0, 12, COLORS.green, nil, true)
    healthTitle:SetText("Health")
    local shieldTitle = Label(control, 70, 13, 0, 24, 12, COLORS.shield, nil, true)
    shieldTitle:SetText("Shield")
    local healthValue = Label(control, 126, 13, 74, 0, 12, COLORS.text, TEXT_ALIGN_RIGHT, true)
    local shieldValue = Label(control, 126, 13, 74, 24, 12, COLORS.text, TEXT_ALIGN_RIGHT, true)
    control:SetHidden(true)
    return {
        control = control, healthValue = healthValue,
        health = CreateMeter(control, 200, 11, 0, 13, "gradient"),
        shield = {value = shieldValue, meter = shield},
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
    local combatStart = row.playerDetails and 0.45 or 0.6
    local combatAlpha = alertResize.Ease(Clamp((progress - combatStart) / (1 - combatStart), 0, 1))
    local meters = row.combatMeters.control
    meters:SetHidden(combatAlpha == 0)
    meters:SetAlpha(combatAlpha)
    if not row.playerDetails and combatAlpha > 0 then
        local metersY = row.contentHeight - 52
        if controlLayout[meters].y ~= metersY then AnchorControl(meters, TOPLEFT, row.control, 8, metersY) end
    end
    if row.playerDetails then
        local detailAlpha = 1 - alertResize.Ease(Clamp(progress / 0.45, 0, 1))
        local details = row.playerDetails.control
        details:SetHidden(detailAlpha == 0)
        details:SetAlpha(detailAlpha)
        row.className:SetHidden(combatAlpha == 0)
        row.className:SetAlpha(combatAlpha)
        row.roleName:SetHidden(combatAlpha == 0)
        row.roleName:SetAlpha(combatAlpha)

        local action = row.action
        local actionY = row.contentHeight - (row.detailsAt or 25) - 24
        local travelX = action.mode and 54 or 142
        local travelBounds, buttonBounds = controlLayout[action.travelButton], controlLayout[action.button]
        if travelBounds.x ~= travelX or travelBounds.y ~= actionY then
            AnchorControl(action.travelButton, TOPLEFT, row.details, travelX, actionY)
        end
        if buttonBounds.y ~= actionY then AnchorControl(action.button, TOPLEFT, row.details, 116, actionY) end
        action.button:SetAlpha(detailAlpha)
        action.travelButton:SetAlpha(detailAlpha)
        action.button:SetHidden(detailAlpha == 0 or not action.mode)
        action.travelButton:SetHidden(detailAlpha == 0 or not action.travelTarget)
    end
end

function groupLayout.UpdateCombatMeters(row, unit, current, maximum, status)
    local meters = row.combatMeters
    local ratio = Ratio(current, maximum)
    local percent = NumberText(math.floor(ratio * 100 + 0.5)) .. " percent"
    meters.healthValue:SetText(unit and (NumberText(current) .. "  " .. percent) or status)
    SetMeter(meters.health, ratio, HealthColor(ratio))
    SetShield(meters.shield, unit and ReadShield(unit) or nil, maximum)
    if not unit then meters.shield.value:SetText("Unavailable") end
    groupLayout.FadeModeContent(row)
end

function groupLayout.SetRowMode(row, mode)
    if row.modeLayout == mode then return end
    row.modeLayout = mode
    local action = row.action
    row.health.track.control:SetHidden(mode)
    row.shield.control:SetHidden(mode or not settings.showGroupShield)
    row.maximum:SetHidden(mode)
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
        row.className:SetHidden(false)
        row.className:SetAlpha(1)
        row.roleName:SetAlpha(1)
    end
    if not mode and action then
        action.button:SetAlpha(1)
        action.travelButton:SetAlpha(1)
        action.button:SetHidden(not action.mode)
        action.travelButton:SetHidden(not action.travelTarget)
        local travelX = action.mode and 54 or 142
        AnchorControl(action.button, TOPLEFT, row.details, 116, 14)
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
    local buffs = CreateBuffs(card, 7, 23, 200, 8, 22)
    local health = CreateMeter(card, 200, 7, 8, 49)
    local shieldControl = Control(card, CT_CONTROL, 200, 21, 8, 58)
    local shieldTitle = Label(shieldControl, 38, 14, 0, 6, 10, COLORS.muted)
    shieldTitle:SetText("Shield")
    local shield = {
        control = shieldControl,
        value = Label(shieldControl, 54, 14, 146, 6, 11, COLORS.text, TEXT_ALIGN_RIGHT),
        meter = CreateMeter(shieldControl, 200, 5, 0, 0),
    }
    local detailsY = 57 + groupLayout.ShieldSpace()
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
    matrix.RoundPanel(background)

    self.control, self.width = panel, width
    self.name = Label(panel, contentWidth - healthWidth - 12, 20, padding, 8, 14, COLORS.text, nil, true, true)
    self.health = Label(panel, healthWidth, 20, 0, 0, 11, COLORS.text, TEXT_ALIGN_RIGHT, true, true)
    AnchorControl(self.health, TOPRIGHT, panel, -padding, 8)
    self.percent = Label(panel, self.percentWidth, 16, 0, 0, 12, COLORS.text, TEXT_ALIGN_RIGHT, true, true)
    AnchorControl(self.percent, TOPRIGHT, panel, -padding, 28)
    self.meter = CreateMeter(panel, contentWidth - self.percentWidth - 6, 8, padding, 32, "flat")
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
    local combatTop = mode and 0 or self.combatTop
    local upkeepGap = mode and playerLayout.panels:PanelGap() or self.upkeepGap
    local scale = upkeep:GetScale() * (1 + 0.20 * combatProgress)
    if panel:GetScale() ~= scale then panel:SetScale(scale) end

    local width = indicators.width
    if self.width ~= width then
        self.width = width
        local contentWidth = width - 2 * self.padding
        local meterWidth = contentWidth - self.percentWidth - 6
        panel:SetWidth(width)
        self.name:SetWidth(contentWidth - self.healthWidth - 12)
        playerLayout.ResizeMeter(self.meter, meterWidth)
        self.debuffs.width = contentWidth
        self.debuffs.control:SetWidth(contentWidth)
        self.lastTargetLabel:SetWidth(contentWidth)
        for _, label in ipairs(self.detailLines) do label:SetWidth(contentWidth) end
    end

    local parent, relativePoint, x, y = root, TOP, 0, combatTop
    if combatProgress == 0 then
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

function indicatorLayout.target:ReadDetails(target)
    local unit = self.unitTag
    local reaction = GetUnitReaction(unit)
    local enemy = reaction == UNIT_REACTION_HOSTILE or reaction == UNIT_REACTION_NEUTRAL
    local isPlayer = IsUnitPlayer(unit)
    target.reaction = reaction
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
    local shield = target and target.shield or 0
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
        AnchorControl(self.reaction, TOPLEFT, panel, self.padding, (self.baseHeight - 4) * heightScale)
        AnchorControl(self.shieldValue, TOPRIGHT, panel, -self.padding, (self.baseHeight - 4) * heightScale)
        self.debuffs.control:SetScale(heightScale)
    end
    local disposition = target and self.reactions[target.reaction]
    local reactionText = disposition and disposition[1] or ""
    if target and target.difficulty then reactionText = reactionText .. "  ·  " .. target.difficulty end
    local shieldText = shield > 0 and ("Shield " .. NumberText(shield)) or ""
    local width = self.width - 2 * self.padding
    self.reaction:SetWidth(shield > 0 and width - self.healthWidth - 8 or width)
    SetThemedColor(self.reaction, disposition and COLORS[disposition[2]] or COLORS.muted)
    self.reaction:SetText(reactionText)
    self.shieldValue:SetText(shieldText)

    local y = self.baseHeight - 4
    if reactionText ~= "" or shieldText ~= "" then y = y + self.detailHeight end
    local showLastTarget = target ~= nil and not hasTarget
    self.lastTargetLabel:SetHidden(not showLastTarget)
    if showLastTarget then
        AnchorControl(self.lastTargetLabel, TOPLEFT, panel, self.padding, y * heightScale)
        y = y + self.detailHeight
    end
    local details = target and {target.identity, target.title, target.targetName} or {"", "", ""}
    for index, label in ipairs(self.detailLines) do
        local value = details[index]
        label:SetText(value)
        label:SetHidden(value == "")
        if value ~= "" then
            AnchorControl(label, TOPLEFT, panel, self.padding, y * heightScale)
            y = y + self.detailHeight
        end
    end

    if refreshDebuffs then UpdateBuffs(self.debuffs, hasTarget and self.unitTag or nil, now, target ~= nil, false) end
    if self.debuffs.height > 0 then
        AnchorControl(self.debuffs.control, TOPLEFT, panel, self.padding, (y + 3) * heightScale)
        y = y + self.debuffs.height + 7
    end
    local height = math.max(self.baseHeight, y + 4) * heightScale
    if panel:GetHeight() ~= height then panel:SetHeight(height) end
end

function indicatorLayout.target:Refresh(now, refreshDebuffs)
    local unit = self.unitTag
    if not ticking or not settings.showTargetInfo then
        self.control:SetHidden(true)
        return
    end

    local name = DoesUnitExist(unit) and UnitName(unit) or ""
    local hasTarget = name ~= ""
    local target = self.lastTarget
    refreshDebuffs = refreshDebuffs or self.hasTarget ~= hasTarget
    if hasTarget then
        target = target or {}
        self.lastTarget = target
        refreshDebuffs = refreshDebuffs or target.rawName ~= name
        target.rawName = name
        local level = UnitLevelText(unit)
        target.health, target.maximum = ReadPower(unit, POWER_HEALTH)
        target.shield = math.max(0, ReadShield(unit))
        local marker = GetUnitTargetMarkerType(unit)
        if marker and marker ~= TARGET_MARKER_TYPE_NONE then
            local icon = ZO_GetPlatformTargetMarkerIcon(marker)
            if icon and icon ~= "" then name = zo_iconFormat(icon, 16, 16) .. " " .. name end
        end
        target.name = level and (level .. "  " .. name) or name
        if refreshDebuffs then self:ReadDetails(target) end
    end
    local health, maximum, shield = 0, 0, 0
    if target then health, maximum, shield = target.health, target.maximum, target.shield end
    self.name:SetText(target and target.name or "No target")
    self.health:SetText(maximum > 0 and (NumberText(health) .. " / " .. NumberText(maximum)) or "")
    local ratio = Ratio(health, maximum)
    self.percent:SetText(maximum > 0 and PercentText(ratio) or "")
    SetMeter(self.meter, ratio, unpack(ThemeColor(COLORS.red)))
    self.shield:SetHidden(shield <= 0 or maximum <= 0)
    if shield > 0 and maximum > 0 then self.shield:SetWidth(math.max(1, self.meter.maxWidth * Ratio(shield, maximum))) end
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
    row.roleName:SetHidden(not mode and not settings.showGroupRoles)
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
        matrix.PaintPanel(view.background, ThemeColor(COLORS.panel), ThemeColor(COLORS.border))
    end
    return scale
end

function groupLayout.SizePlayerCard(row, mode, scaleChanged)
    local contentHeight = groupLayout.CardHeight(row.action)
    local height = contentHeight + groupLayout.PositionBuffStrip(row.buffs, row.card, mode and contentHeight)
    local contentChanged = contentHeight ~= row.contentHeight
    row.contentHeight = contentHeight
    local heightChanged = height ~= row.cardHeight
    local _, paddingY = groupLayout.FramePadding()
    groupLayout.PadFrame(row.background, row.card)
    row.background:SetHeight(height + 2 * paddingY)
    local detailsY = mode and 25 or 57 + groupLayout.ShieldSpace()
    if heightChanged then
        row.cardHeight = height
        row.card:SetHeight(height)
    end
    if contentChanged or row.detailsAt ~= detailsY then
        row.detailsAt = detailsY
        row.details:SetHeight(contentHeight - detailsY)
        AnchorControl(row.details, TOPLEFT, row.card, 8, detailsY)
    end
    if heightChanged or scaleChanged then row.control:SetHeight(height * row.alertScale) end
end

local function UpdateGroupHealthAlert(row, lowHealth, now, instant)
    local previousScale = row.alertScale
    local mode = row.action and playerLayout:IsMode()
    local scale = alertResize.UpdatePanel(row, lowHealth, now,
        mode and 0 or settings.groupHealthAlertGrowth, settings.groupHealthAlertFlashSpeed, settings.groupHealthAlertColor, instant)
    local scaleChanged = scale ~= previousScale
    groupLayout.SizePlayerCard(row, mode, scaleChanged)
    if scaleChanged then SetLayoutWidth(row.control, GROUP_CARD_WIDTH * scale) end
    return scale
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
    SetMeter(row.health, ratio, HealthColor(ratio))

    local alertScale = UpdateGroupHealthAlert(row, lowHealth, now)
    local paddingX, paddingY = groupLayout.FramePadding()
    local cardWidth = (GROUP_CARD_WIDTH + 2 * paddingX) * groupLayout.widthRatio
    local alertWidth = cardWidth * (1 + settings.groupHealthAlertGrowth / 100)
    local groupScale = settings.scale * settings.groupHeight / 10000
    local previewScale = math.min(groupScale, math.max(1, preview.container:GetWidth() - 8) / alertWidth)
    local height = (row.cardHeight + 2 * paddingY) * alertScale
    AnchorControl(row.control, TOPLEFT, groupPreviewWindow, paddingX * alertScale, paddingY * alertScale)
    groupPreviewWindow:SetScale(previewScale)
    groupPreviewWindow:SetAlpha(settings.opacity / 100)
    groupPreviewWindow:SetDimensions(cardWidth * alertScale, height)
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
    UpdatePlayerAttributeAlert(playerAlertPreview.view, nil, GetFrameTimeSeconds(), RESOURCE_PANEL_HEIGHT, true)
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
    playerAlertPreviewWindow = CreatePreviewWindow(container, width, RESOURCE_PANEL_HEIGHT + 2 * paddingY, StopPlayerAlertPreview)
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
        meter = CreateMeter(shieldControl, 200, 5, 0, 0),
        value = Label(shieldControl, 70, 14, 130, 5, 11, COLORS.text, TEXT_ALIGN_RIGHT),
    }
    local row = {
        control = control, background = background, cardHeight = height, alertScale = 1, label = label, shield = shield,
        name = Label(control, 147, 17, 8, 4, 13, COLORS.text, nil, true),
        percent = Label(control, 54, 17, 154, 4, 11, COLORS.text, TEXT_ALIGN_RIGHT, false, true),
        health = CreateMeter(control, 200, 7, 8, 24, "flat"),
        maximum = Label(control, 82, 14, 126, 34, 11, COLORS.muted, TEXT_ALIGN_RIGHT, false, true),
        buffs = CreateBuffs(control, 7, 23, 200, 8, height),
    }
    matrix.PositionCompanion(row)
    local panels = playerLayout.panels
    local function Redraw() groupLayout:PositionFrames() end
    local target = panels:OffsetTarget(background, {x = "companionOffsetX", y = "companionOffsetY"},
        Redraw, groupWindow, groupLayout)
    panels:EnableResize(target, "companion", Redraw)
    target.related = groupLayout.dragTarget
    panels:Bind(background, target)
    panels:Bind(control, target)
    panels:AddCorners(background)
    return row
end

function groupLayout:SizeCompanion(row)
    local mode = playerLayout:IsMode()
    local progress = mode and playerLayout.mode.progress or 0
    local regularHeight = not mode and settings.showCompanionShield and 74 or 52
    local contentHeight = playerLayout.mode.Mix(regularHeight, 110, progress)
    local height = contentHeight + self.PositionBuffStrip(row.buffs, row.control, contentHeight)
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
    local inCombat = mode and playerLayout.mode.target == 1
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
    row.label:SetHidden(inCombat)
    row.health.track.control:SetHidden(mode)
    if mode then
        if not row.combatMeters then row.combatMeters = self.CreateCombatMeters(row.control) end
        self.UpdateCombatMeters(row, maximum > 0 and unit, current, maximum, "Away")
    else
        if row.combatMeters then row.combatMeters.control:SetHidden(true) end
        SetMeter(row.health, ratio, HealthColor(ratio))
        if settings.showCompanionShield then
            SetShield(row.shield, maximum > 0 and ReadShield(unit) or nil, maximum)
        end
    end
end

function groupLayout:AnchorWindow()
    groupWindow:ClearAnchors()
    local left = playerLayout:IsMode() and 0 or settings.groupLeft
    groupWindow:SetAnchor(TOPLEFT, root, TOPLEFT, left, settings.groupTop)
end

function groupLayout:ConfiguredScale()
    local panels = playerLayout.panels
    return settings.scale * settings.groupHeight / 10000 * panels:ModeScale() * panels:Scale("group")
end

function groupLayout:FitAboveChat(scale, left, right, bottom)
    local chat = playerLayout:IsMode() and matrix.VisibleChatFrame()
    if not chat then return scale end

    local groupLeft, groupTop = groupWindow:GetLeft(), groupWindow:GetTop()
    if groupLeft + right * scale <= chat:GetLeft() or groupLeft + left * scale >= chat:GetRight() then return scale end
    local available = chat:GetTop() - groupTop - playerLayout.panels:PanelGap()
    if available <= 0 or bottom <= 0 then return scale end
    return math.min(scale, available / bottom)
end

function groupLayout:PositionFrames()
    local firstY = self.size > 0 and settings.showGroupHeading and GROUP_HEADING_HEIGHT or 0
    local columnX, columnWidth, rowY, totalHeight = 0, 0, firstY, self.minimumHeight
    local rowCount = self.size + (self.companionVisible and 1 or 0)
    local companionFirst = self.companionVisible and settings.companionPlacement ~= "last"
    local companionIndex = self.companionVisible and (companionFirst and 1 or rowCount)
    local rowsPerColumn = settings.groupRowsPerColumn
    local paddingX, paddingY = self.FramePadding()
    local scale = self:ConfiguredScale()
    local rowGap = playerLayout.panels:PanelGap() / scale
    local columnGap = rowGap / self.widthRatio
    local visibleLeft, visibleRight, visibleBottom = 0, firstY > 0 and GROUP_CARD_WIDTH * self.widthRatio or 0, firstY
    for index = 1, rowCount do
        if (index - 1) % rowsPerColumn == 0 then
            columnX = columnX + columnWidth
            columnWidth, rowY = 0, firstY
        end
        local partyIndex = index - (companionFirst and 1 or 0)
        local row = index == companionIndex and self.companion or groupRows[partyIndex]
        local rowScale = row.alertScale
        if row == self.companion then
            local companionScale = playerLayout.panels:Scale("companion")
            row.control:SetScale(companionScale)
            rowScale = rowScale * companionScale
        end
        local rowX, cardY = columnX + paddingX * rowScale, rowY + paddingY * rowScale
        if row == self.companion then
            rowX = rowX + settings.companionOffsetX
            cardY = cardY + settings.companionOffsetY
        end
        if row.x ~= rowX or row.y ~= cardY then
            AnchorControl(row.control, TOPLEFT, groupWindow, rowX, cardY)
            row.x, row.y = rowX, cardY
        end
        local frameWidth = (GROUP_CARD_WIDTH + 2 * paddingX) * rowScale
        local frameHeight = (row.cardHeight + 2 * paddingY) * rowScale
        local frameLeft = rowX - paddingX * rowScale
        visibleLeft = math.min(visibleLeft, frameLeft * self.widthRatio)
        visibleRight = math.max(visibleRight, (frameLeft + frameWidth) * self.widthRatio)
        visibleBottom = math.max(visibleBottom, cardY + (row.cardHeight + paddingY) * rowScale)
        rowY = rowY + frameHeight + rowGap
        columnWidth = math.max(columnWidth, frameWidth + columnGap)
        totalHeight = math.max(totalHeight, rowY)
    end
    groupWindow:SetWidth(math.max(1, columnX + columnWidth - columnGap) * self.widthRatio)
    groupWindow:SetHeight(totalHeight)
    local fittedScale = self:FitAboveChat(scale, visibleLeft, visibleRight, visibleBottom)
    if groupWindow:GetScale() ~= fittedScale then groupWindow:SetScale(fittedScale) end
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
            local online = isLocal or IsUnitOnline(tag)
            local visible = visibility == "all" or online
                and (visibility ~= "area" or isLocal or IsGroupMemberInSameWorldAsPlayer(tag))
            if visible and (settings.showOwnGroupCard or not isLocal) then
                local unit = isLocal and PLAYER or tag
                local account = GetUnitDisplayName(tag) or ""
                local name = settings.groupNameFormat == "account" and account ~= "" and account or UnitName(unit)
                members[#members + 1] = {
                    tag = tag, unit = unit, index = index, name = name, account = account,
                    leader = IsUnitGroupLeader(tag) == true, role = GetGroupMemberSelectedRole(tag),
                    sortName = sort == "name" and zo_strlower(name) or nil,
                }
            end
        end
    end
    if sort == "eso" then return end
    local rank = self.roleOrder
    table.sort(members, function(left, right)
        if sort == "leader" and left.leader ~= right.leader then return left.leader end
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
    playerLayout.trace.Sample("group-frames", "size", size, "companion-visible", groupLayout.companionVisible == true)
    local visible = size > 0 or groupLayout.companionVisible
    groupWindow:SetHidden(not visible)
    if not visible then return end
    groupHeading:SetHidden(size == 0 or not settings.showGroupHeading)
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
        if mode then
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
            if not inCombat then row.name.tooltip = row.detailsTooltip end
            groupLayout.UpdateCombatMeters(row, hasHealth and unit, current, maximum, online and "Away" or "Offline")
        else
            row.percent:SetHidden(false)
            row.percent:SetText(hasHealth and (settings.groupPercent and PercentText(ratio) or "") or (online and "Away" or "Offline"))
            row.maximum:SetText(settings.groupMax and hasHealth and "Max " .. NumberText(maximum) or "")
            SetMeter(row.health, ratio, HealthColor(ratio))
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

function playerLayout:SkillPanelMetrics()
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
    if controlLayout[skillPanel].width ~= width then SetLayoutWidth(skillPanel, width) end
    skillPanel:SetHeight(height)
    return width, height, activeY, paddingY
end

function playerLayout:PlaceSkillPanel(x, top, scale, activeY, paddingY)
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

function playerLayout:PlaceQuickslots(x, top, scale, paddingY, gutter)
    quickslots.background:SetScale(scale)
    quickslots.control:SetScale(scale)
    AnchorControl(quickslots.background, TOP, playerWindow, x, top)
    AnchorControl(quickslots.control, TOP, playerWindow, x + gutter * scale / 2, top + paddingY * scale)
end

function playerLayout:AnchorPlayerWindow(bottomOffset)
    if self.playerBottomAnchor == bottomOffset then return end
    self.playerBottomAnchor = bottomOffset
    AnchorControl(playerWindow, BOTTOM, root, 0, bottomOffset)
end

function playerLayout:PositionModePanels()
    local progress, mix = self.mode.progress, self.mode.Mix
    local baseScale = settings.scale * settings.playerHeight / 10000 * self.panels:ModeScale()
    local gap = self.panels:PanelGap() / baseScale
    local gapX = gap / self.widthRatio
    local skillWidth, skillHeight, activeY, skillPadding = self:SkillPanelMetrics()
    local paddingX, paddingY = self:AttributePadding()
    local explorationSkillHeight = skillBars.active.height + 2 * skillPadding
    local attributesWidth = ResizeAttributeLayout(resources, progress, skillWidth, explorationSkillHeight)
    local meterHeight = mix(explorationSkillHeight - 2 * paddingY, resources.alertHeight, progress)
    resources.card:SetHeight(meterHeight)
    resources.control:SetHeight(meterHeight)
    resources.background:SetHeight(meterHeight + 2 * paddingY)
    local restoredAlpha = alertResize.Ease(Clamp((progress - 0.25) / 0.75, 0, 1))
    for _, resource in ipairs({resources.primary[1], resources.primary[2], resources.shield}) do
        resource.control:SetAlpha(restoredAlpha)
        resource.control:SetHidden(restoredAlpha == 0)
    end

    local skillScale = self.panels:Scale("abilities") * 0.94
    local attributeScale = self.panels:Scale("attributes")
    local viewportWidth = (root:GetWidth() - 24) / (self.widthRatio * baseScale)
    local explorationWidth = 2 * skillWidth * skillScale + gapX
    local fit = math.min(1, viewportWidth / explorationWidth)
    local explorationScale = skillScale * fit
    local explorationOffset = (skillWidth * skillScale + gapX) * fit / 2
    local battleAttributeScale = math.min(attributeScale * 1.24, viewportWidth / (ResourceLayoutWidth(HealthSectionWidth()) + 2 * paddingX))
    local battleSkillScale = math.min(skillScale * 1.22, viewportWidth / skillWidth)
    local abilityScale = mix(explorationScale, battleSkillScale, progress)
    local meterScale = mix(explorationScale, battleAttributeScale, progress)
    local abilityX = -explorationOffset * (1 - progress)
    local meterX = explorationOffset * (1 - progress)
    local abilityHeight = skillHeight * abilityScale
    local attributeHeight = (meterHeight + 2 * paddingY) * meterScale
    local meterBottom = (abilityHeight + gap) * progress
    local dockHeight = math.max(abilityHeight, meterBottom + attributeHeight)

    local quickWidth, quickHeight, quickPadding, gutter = self:QuickslotMetrics()
    local quickScale = math.min(self.panels:Scale("quickslots"), viewportWidth / quickWidth)
    local buffWidth = controlLayout[playerBuffs.control].width
    local buffScale = math.min(self.panels:Scale("buffs"), viewportWidth / buffWidth)
    local nameHeight = settings.showPlayerName and PLAYER_NAME_HEIGHT or 0
    local buffHeight = (nameHeight + playerBuffs.height) * buffScale
    local quickTop = dockHeight + gap + quickHeight * quickScale
    local accessoriesHeight = buffHeight > 0 and gap + buffHeight or 0
    local bottom = quickTop + accessoriesHeight
    self:AnchorPlayerWindow(0)
    if playerWindow:GetScale() ~= baseScale then playerWindow:SetScale(baseScale) end
    local dockWidth = math.max(explorationWidth * fit, (attributesWidth + 2 * paddingX) * meterScale, skillWidth * abilityScale)
    playerWindow:SetWidth(math.max(dockWidth, quickWidth * quickScale, buffWidth * buffScale) * self.widthRatio)
    playerWindow:SetHeight(bottom)
    self:PlaceSkillPanel(abilityX, bottom - abilityHeight, abilityScale, activeY, skillPadding)
    resources.control:SetScale(meterScale)
    AnchorControl(resources.control, TOP, playerWindow, meterX, bottom - meterBottom - attributeHeight + paddingY * meterScale)

    self:PlaceQuickslots(0, bottom - quickTop, quickScale, quickPadding, gutter)
    playerName:SetScale(buffScale)
    playerBuffs.control:SetScale(buffScale)
    AnchorControl(playerName, TOP, playerWindow, 0, 0)
    AnchorControl(playerBuffs.control, TOP, playerWindow, 0, nameHeight * buffScale)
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
    local nameVisible = settings.showPlayerName
    local attributesVisible = mode or settings.showAttributes
    local skillsVisible = playerLayout:AbilitiesVisible()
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
    local buffsVisible = playerLayout:BuffsVisible()
    local quickslotsVisible = playerLayout:QuickslotsVisible()
    playerWindow:SetHidden(not (nameVisible or attributesVisible or skillsVisible or buffsVisible or quickslotsVisible))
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
        GeurtsWoodlandQuickslotPicker:Close()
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
    for index = 1, groupLayout.size do
        if groupRows[index].alertScaleStarted then return true end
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
    if playerResized then playerLayout:PositionPanels() end
    local groupResized = false
    for index = 1, groupLayout.size do
        local row = groupRows[index]
        if row.alertScaleStarted then
            UpdateGroupHealthAlert(row, row.alertStarted ~= nil, now)
            groupResized = true
        end
    end
    if groupResized then groupLayout:PositionFrames() end
    if playerResized or groupResized then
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

function alertResize.OnPowerUpdate(_, unit, _, power, current, maximum, effective)
    if unit ~= PLAYER or not ticking or not (settings.showAttributes or playerLayout:IsMode()) then return end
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
            if settings.showTargetInfo then add(unitFrames, ZO_UnitFrames_GetUnitFrame(indicatorLayout.target.unitTag)) end
            if (mode or settings.hideDefaultGroup) and settings.showGroup then
                for index = 1, GetGroupSize() do
                    local tag = GetGroupUnitTagByIndex(index)
                    if tag then add(unitFrames, ZO_UnitFrames_GetUnitFrame(tag)) end
                end
            end
            if settings.hideDefaultCompanion and groupLayout.companionVisible then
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
        playerLayout:UpdatePerformanceMonitor()
        RefreshHoveredTooltip(now)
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

function playerLayout:LayoutMinimapStack()
    local minimap = self:IsMode() and _G.GeurtsESOBeastMinimapWindow
    local width = minimap and (minimap:GetRight() - minimap:GetLeft())
    local lootLog = self.lootLog
    local gap = self.panels:PanelGap()
    local available = width and root:GetBottom() - minimap:GetBottom() - 2 * gap
    if not width or width <= 0 or available <= 0 then
        lootLog:DockTo()
        questTracker:DockTo()
        return
    end

    local questReserve = math.min(available / 2, questTracker:MinimumDockHeight(width))
    lootLog:DockTo(minimap, width, available - questReserve)
    local lootHeight = lootLog.panel:GetBottom() - lootLog.panel:GetTop()
    questTracker:DockTo(lootLog.panel, width, available - lootHeight)
end

local function ApplySettings()
    playerLayout.trace.Event("apply-settings", "enabled", settings.enabled, "scale", settings.scale, "opacity", settings.opacity)
    ApplyTheme()
    if not playerLayout:QuickslotsVisible() then GeurtsWoodlandQuickslotPicker:Close() end
    GeurtsWoodlandQuickslotPicker:ApplySettings()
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
    groupLayout:AnchorWindow()
    cursorHotkey.control:SetAlpha(opacity)
    indicatorLayout.target.control:SetAlpha(opacity)
    matrix.PositionIndicators()
    AnchorIndicators()
    playerLayout:ApplyPerformanceMonitorExpansion()
    playerLayout:PositionPerformanceMonitor()
    matrix.UpdateCompass(true)
    matrix.UpdateChatFrame()
    playerLayout:LayoutMinimapStack()
    questTracker:Refresh()
    playerLayout.lootLog:ApplyAppearance()
    cursorHotkey:Anchor()
    nextDetailRefresh = 0
    if ticking then Refresh() end
    playerLayout:ApplyModeVisibility()
end

function playerLayout:FadeModeCompass()
    local mode, frame = self.mode, ZO_CompassFrame
    if not frame then return end
    local progress = ticking and self:IsMode() and mode.progress or 0
    -- ESO swaps the compass for its boss health bar during boss encounters.
    if COMPASS_FRAME and COMPASS_FRAME:GetBossBarActive() then progress = 0 end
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
    local exploration = 1 - progress
    local opacity = settings.opacity / 100
    indicators.control:SetAlpha(opacity * exploration)
    indicators.control:SetHidden(not ticking or not self:UpkeepVisible() or exploration == 0)
    local monitor = self.performanceMonitor
    local replacesNative = settings.enabled and settings.showPerformanceMonitor
    if PERFORMANCE_METER_FRAGMENT and monitor.replacesNative ~= replacesNative then
        PERFORMANCE_METER_FRAGMENT:SetHiddenForReason(ADDON, replacesNative, 0, 0)
        monitor.replacesNative = replacesNative
    end
    local wasHidden = monitor.control:IsHidden()
    monitor.control:SetAlpha(opacity)
    monitor.control:SetHidden(not ticking or not replacesNative)
    if wasHidden then self:UpdatePerformanceMonitor() end
    cursorHotkey.control:SetHidden(not ticking or not settings.showCursorHotkey or IsInGamepadPreferredMode()
        or not self:ShowsForCombat(settings.cursorCombatVisibility))
    questTracker:SetModeFade(exploration)
    local lootFade = 0
    if settings.showLootLog then
        if locked then
            lootFade = exploration
        elseif self:ShowsForCombat(settings.lootCombatVisibility) then
            lootFade = 1
        end
    end
    self.lootLog.panel:SetAlpha(opacity * lootFade)
    self.lootLog:SetVisible(ticking and lootFade > 0)
    self:FadeModeCompass()

    local modeScale = self.panels:ModeScale()
    if locked ~= self.panels.geurtsyMode or progress ~= self.panels.geurtsyProgress or modeScale ~= self.panels.geurtsyScale then
        self.panels.geurtsyMode, self.panels.geurtsyProgress, self.panels.geurtsyScale = locked, progress, modeScale
        CALLBACK_MANAGER:FireCallbacks("GeurtsESOBeastModeChanged", locked, progress, modeScale)
    end
end

function playerLayout:SyncMode(animate, inCombat)
    local mode = self.mode
    local active = self:IsMode() and ticking
    if inCombat == nil and active then inCombat = IsUnitInCombat(PLAYER) end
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
        if groupLayout.size > 0 or groupLayout.companionVisible then groupLayout:PositionFrames() end
        self:ApplyModeVisibility()
        if fraction == 1 then EVENT_MANAGER:UnregisterForUpdate(mode.updateName) end
    end)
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
    if not shouldTick or not playerLayout:IsMode() then playerLayout:SetFreeLookFov(false) end
    playerLayout.interaction:ConfigureTravel(settings.enabled and activeCharacter and (settings.showSkills or playerLayout:IsMode())
        and settings.showWayshrineQuestPicker and settings.interactionPlacement ~= "off")
    questTracker:SetHUDState(activeCharacter, shouldTick and (playerLayout:IsMode() or playerLayout:ShowsForCombat(settings.questCombatVisibility)))
    local changed = shouldTick ~= ticking
    ticking = shouldTick
    playerLayout:SyncMode(false)
    if not changed then return end
    playerLayout.trace.Event("renderer", ticking == true)
    if ticking then
        nextDetailRefresh = 0
        Refresh()
        EVENT_MANAGER:RegisterForUpdate(ADDON, 125, Refresh)
    else
        EVENT_MANAGER:UnregisterForUpdate(ADDON)
        GeurtsWoodlandQuickslotPicker:Close()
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
    playerLayout.interaction:ClosePlayerDialog()
    GeurtsWoodlandQuestTravel.Suspend()
    UpdateRunning()
    indicatorLayout.inventoryRequest = nil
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
        local rows = {}
        for index = 1, groupLayout.size do rows[#rows + 1] = groupRows[index].background end
        return panels.MeasureControls(rows)
    end
    groupLayout.dragTarget = group
    panels:Bind(groupWindow, group)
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

    local tracker = panels:PositionTarget(questTracker.panel, "questTrackerPosition",
        function() questTracker:Anchor() end, function(position) questTracker:SetPosition(position) end)
    tracker.resetSize = function()
        settings.questTrackerDimensions = self.CopyDefault(DEFAULTS.questTrackerDimensions)
        questTracker:Refresh()
    end
    questTracker.layoutTarget = tracker
    panels:Bind(questTracker.panel, tracker)

    local monitor = self.performanceMonitor.control
    local function AnchorMonitor() self:PositionPerformanceMonitor() end
    local performance = panels:PositionTarget(monitor, "performanceMonitorPosition", AnchorMonitor)
    panels:EnableResize(performance, "performanceMonitor", AnchorMonitor)
    panels:Bind(monitor, performance)
    panels:AddCorners(monitor)

    local function LayoutMinimapStack() self:LayoutMinimapStack() end
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastMinimapAvailable", LayoutMinimapStack)
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastMinimapLayoutChanged", LayoutMinimapStack)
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
    skillBars = { back = CreateSkillRow(playerWindow, 32), active = CreateSkillRow(playerWindow, ACTIVE_SLOT_SIZE) }
    playerLayout.interaction:Initialize(playerWindow, skillPanel, {
        Control = Control, Backdrop = Backdrop, Label = Label, Width = SetLayoutWidth,
        Color = SetThemedColor, Anchor = AnchorControl, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, SetLabelSize = matrix.SetLabelSize,
        Pulse = matrix.PulsePanel, pulseScale = matrix.panelPulseScale, colors = COLORS,
    })
    GeurtsWoodlandQuestTravel.Initialize(playerLayout.interaction.style, function() return settings.enabled end)
    quickslots = CreateQuickslots(playerWindow)
    GeurtsWoodlandQuickslotPicker:Initialize(root, {
        Control = Control, Backdrop = Backdrop, Label = Label, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, SetLabelSize = matrix.SetLabelSize, colors = COLORS,
    }, settings)
    HUD_UI_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDING then GeurtsWoodlandQuickslotPicker:Close() end
    end)
    for _, callback in ipairs({"OnKeybindingSet", "OnKeybindingCleared", "OnKeybindingsLoaded", "OnInputLanguageChanged"}) do
        KEYBINDINGS_MANAGER:RegisterCallback(callback, function()
            RefreshQuickslotBindings()
            GeurtsWoodlandQuickslotPicker:UpdateBinding()
            for _, refresh in pairs(playerLayout.refreshHotkeyLabels or {}) do refresh() end
        end)
    end
    local moveWidth, moveHeight, moveInset = 48, 28, 8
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
    CreateIndicators()
    indicatorLayout.target:Create()
    playerLayout:CreatePerformanceMonitor()
    cursorHotkey:Initialize(root, playerName, function()
        settings.showCursorHotkey = false
        UpdateRunning()
    end)
    questTracker:Initialize(root, settings, {
        Control = Control, Backdrop = Backdrop, Label = Label, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, Color = SetThemedColor, Anchor = AnchorControl, colors = COLORS,
    })
    playerLayout.panels:Initialize(root, settings, {
        Backdrop = Backdrop, Button = CreateHudButton, RoundPanel = matrix.RoundPanel, colors = COLORS,
    }, DEFAULTS)
    playerLayout.lootLog:Initialize(root, settings, {
        Control = Control, Backdrop = Backdrop, Label = Label, Button = CreateHudButton,
        RoundPanel = matrix.RoundPanel, Color = SetThemedColor, Anchor = AnchorControl, colors = COLORS,
        Pulse = matrix.PulsePanel, pulseScale = matrix.panelPulseScale,
    })
    playerLayout:BindPanelPositions()
    root:SetHandler("OnUpdate", function() matrix.UpdateCompass() end)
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
    if key == "skillExpiryAlertScope" or key == "skillExpiryCombatVisibility"
        or key == "showSkillAlertHotkey" or key == "showSkillAlertElapsed" then
        skillMotion.StopFloats()
    end
    if (key == "lockHudLayout" and value) or (key == "geurtsyMode" or key == "enabled") and playerLayout:IsMode() then
        playerLayout.panels:FinishDrag(false)
        playerLayout.panels:CloseMenu()
        questTracker:FinishResize(false)
    end
    UpdateRunning()
    ApplySettings()
    UpdateGroupPreview()
    UpdateSkillPreview()
    UpdatePlayerAlertPreview()
end

function GeurtsWoodlandHUD_RunHotkey(id, held)
    if id == "FREELOOK_FOV" then
        playerLayout:SetFreeLookFov(held)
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
            if control ~= changed and control.UpdateValue then control:UpdateValue() end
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
                    control.button:SetClickSound(HUD_CLICK_SOUND)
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

        local search = WM:CreateControlFromVirtual(ADDON .. "SettingsSearch", window, "ZO_DefaultEdit")
        local searchWidth = width - contentX - inset - 90
        local searchBackdrop = Backdrop(window, searchWidth, 32, contentX, 23, COLORS.panel, COLORS.border)
        search:SetAnchor(LEFT, searchBackdrop, LEFT, 9, 0)
        search:SetDimensions(searchWidth - 18, 30)
        search:SetFont("ZoFontEdit20NoShadow")
        search:SetDefaultText("Search HUD settings")

        local results = {name = "Search results", controls = {}}
        local previousCategory, emptyLabel
        local entries, indexed = {}, {}
        local function IndexSettings(category, prefix)
            local heading = prefix .. category.name
            for _, option in ipairs(category.controls) do
                local key = option.settingKey or option
                if option.getFunc and option.setFunc and type(option.name) == "string" and not indexed[key] then
                    local text = heading .. " " .. option.name .. " " .. (option.tooltip or "")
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
        clear, clearLabel = CreateHudButton(window, 78, 32, width - inset - 78, 23, ClearSearch, {rounded = true})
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
                func = function() SelectCategory(advanced) end,
            })
            advanced.controls[#advanced.controls + 1] = {
                type = "button", name = group.name,
                func = function() SelectCategory(group) end,
            }
        end

        local function AddSidebarButton(category, y)
            local button = Control(window, CT_BUTTON, sidebarWidth, 32, inset, y)
            button:SetMouseEnabled(true)
            button:SetClickSound(HUD_CLICK_SOUND)
            button:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
            category.highlight = matrix.Solid(button, DL_BACKGROUND, 0.08, 0.24, 0.15, 0.98)
            category.highlight:SetAnchorFill(button)
            category.highlight:SetHidden(true)
            local accent = matrix.Solid(category.highlight, DL_CONTROLS, 0.38, 1, 0.65, 1)
            accent:SetDimensions(2, 26)
            accent:SetAnchor(LEFT, category.highlight, LEFT, 0, 0)
            category.label = Label(button, sidebarWidth - 22, 32, 13, 0, 15, COLORS.muted, nil, true)
            category.label:SetText(category.name)
            category.label:SetMouseEnabled(false)
            button:SetHandler("OnClicked", function(_, mouseButton)
                if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
                if activeCategory == results then ClearSearch() end
                if category.action then
                    category.action()
                else
                    SelectCategory(category)
                end
            end)
        end
        AddSidebarButton(quickSettings, contentY)
        local quickDivider = matrix.Solid(window, DL_BACKGROUND, 0.20, 0.50, 0.33, 0.85)
        quickDivider:SetDimensions(sidebarWidth - 16, 1)
        quickDivider:SetAnchor(TOPLEFT, window, TOPLEFT, inset + 8, contentY + 42)
        local featureLabel = Label(window, sidebarWidth - 16, 20, inset + 8, contentY + 52, 12, COLORS.muted, nil, true)
        featureLabel:SetText("FEATURES")
        for index, category in ipairs(features) do
            AddSidebarButton(category, contentY + 76 + (index - 1) * 38)
        end
        local advancedY = contentY + 76 + #features * 38 + 12
        local advancedDivider = matrix.Solid(window, DL_BACKGROUND, 0.20, 0.50, 0.33, 0.85)
        advancedDivider:SetDimensions(sidebarWidth - 16, 1)
        advancedDivider:SetAnchor(TOPLEFT, window, TOPLEFT, inset + 8, advancedY - 9)
        AddSidebarButton(advanced, advancedY)
        local nextY = advancedY + 38
        if SLASH_COMMANDS["/beastmapsettings"] then
            AddSidebarButton({name = "Minimap Settings", action = SLASH_COMMANDS["/beastmapsettings"]}, nextY)
            nextY = nextY + 38
        end
        if SLASH_COMMANDS["/geurtsbuild"] then
            AddSidebarButton({name = "Build Snapshot Settings", action = function()
                GeurtsSettingsMenu.Open("GeurtsBuildSnapshot")
            end}, nextY)
        end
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
    local enabled = Checkbox("Enable Geurts ESO Beast UI", "enabled")
    local scale = Slider("HUD scale (%)", "scale", 65, 115)
    local opacity = Slider("HUD opacity (%)", "opacity", 35, 100)
    local spacing = Slider("Panel spacing", "playerSectionGap", 4, 48,
        "Sets the minimum gap between visible HUD panels and sections.")
    spacing.disabled = ModeLocksLayout
    local interaction = {
        type = "dropdown", name = "Interaction panel", default = DEFAULTS.interactionPlacement,
        choices = {"Off", "Replace ability bars", "Replace attributes bar", "Near the crosshair"},
        choicesValues = {"off", "abilities", "attributes", "standalone"},
        tooltip = "Choose where interaction and respawn prompts appear on the player HUD.",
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
        Checkbox("Player attributes", "showAttributes"),
        Checkbox("Player buffs", "showBuffs"),
        Checkbox("Ability bars", "showSkills"),
        Checkbox("Potions and quickslots", "showQuickslots"),
        Checkbox("Party frames", "showGroup"),
        Checkbox("Companion frame", "showCompanion", nil, true),
        Checkbox("Upkeep panel", "showIndicators"),
        Checkbox("Target information", "showTargetInfo",
            "Show target details below Upkeep and keep the last target visible when you look away. Moves to the top in combat."),
        Checkbox("FPS and Ping monitor", "showPerformanceMonitor", "Show frame rate and server latency in place of ESO's performance meters. Geurtsy Mode keeps the stats expanded."),
        Checkbox("Quest tracker", "showQuestTracker"),
        Checkbox("Loot Log panel", "showLootLog"),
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
        CombatVisibility("Upkeep panel visibility", "upkeepCombatVisibility"),
        CombatVisibility("Player buff visibility", "buffsCombatVisibility"),
        CombatVisibility("QuickSlot bar visibility", "quickslotsCombatVisibility",
            "Choose when the bar is visible. QuickSlot keybindings still work when the bar is hidden."),
        CombatVisibility("Cursor Key visibility", "cursorCombatVisibility"),
    }}
    local hotkeys = {name = "Hotkeys", controls = {
        {type = "description", text = "Select a key button to assign a shortcut. Existing QuickSlot bindings are in ESO's Controls menu."},
    }}
    for _, shortcut in ipairs(playerLayout.hotkeys) do
        local actionName = "GEURTS_WOODLAND_" .. shortcut.id
        hotkeys.controls[#hotkeys.controls + 1] = {
            type = "custom", minHeight = 30, maxHeight = 30,
            createFunc = function(control)
                local width = control:GetWidth()
                local label = Label(control, width - 155, 30, 0, 0, 15, COLORS.text, nil, true, true)
                label:SetText(shortcut.name)
                local button, valueLabel = CreateHudButton(control, 144, 28, width - 144, 0, function()
                    local layer, category, action = GetActionIndicesFromName(actionName)
                    if not layer then return end
                    ZO_Dialogs_ShowDialog("BINDINGS", {
                        layerIndex = layer, categoryIndex = category, actionIndex = action, bindingIndex = 1,
                        localizedActionName = GetString(_G["SI_BINDING_NAME_" .. actionName]),
                    })
                end, {rounded = true})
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
    local pickerChoices, pickerValues = GeurtsWoodlandQuickslotPicker.FilterChoices()
    local lootChoices, lootValues = playerLayout.lootLog.HistoryChoices()
    local features = {
        combatDisplay, hotkeys, nativeUI,
        { name = "Player Attributes", controls = {
            Checkbox("Player attributes", "showAttributes", "Magicka, Health, Stamina, and their secondary meters."),
            { type = "header", name = "Resource values" },
            Checkbox("Maximum attribute values", "attributeMax"), Checkbox("Attribute percentages", "attributePercent"),
            { type = "header", name = "Secondary meters" },
            Checkbox("Player shield bar", "showPlayerShield"), Checkbox("XP bar", "showXP"),
            Checkbox("XP current / required", "showXPProgress"), Checkbox("Mount stamina bar", "showMountStamina"),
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
            Checkbox("Character name", "showPlayerName"),
            Checkbox("Player effect bar", "showBuffs"),
            { type = "header", name = "Effects on screen" },
            Checkbox("Beneficial effects", "showPlayerBeneficialBuffs"),
            Checkbox("Debuffs", "showPlayerDebuffs", "Show harmful effects with red borders."),
            Checkbox("Permanent effects", "showPermanentBuffs", "Include effects without an expiry timer, such as Mundus boons."),
            Checkbox("Recall cooldown", "showRecallBuff", "Show when your wayshrine recall cost will return to normal."),
            SettingsChoice("Player effect order", "playerBuffOrder",
                {"Debuffs and utility first", "Soonest expiry first", "Name A–Z"}, {"priority", "expiry", "name"}),
            { type = "header", name = "Effect readouts" },
            Checkbox("Buff countdowns", "showBuffTimers"), Checkbox("Buff stack counts", "showBuffStacks"),
            Checkbox("Buff hover tooltips", "buffTooltips"),
        } },
        { name = "Ability Bars", controls = {
            Checkbox("Ability bars", "showSkills"),
            CombatVisibility("Ability bar visibility", "skillCombatVisibility",
                "Choose when the custom ability bars appear. Geurtsy Mode keeps its ability bars visible."),
            { type = "header", name = "Bars and keys" },
            Checkbox("Show both skill bars", "bothSkills"),
            Checkbox("Ability hotkeys", "showSkillHotkeys"),
            Checkbox("Back bar hotkeys", "showBackBarHotkeys"),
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
            Checkbox("Ability cooldown counters", "showSkillCooldowns"), Checkbox("Ability hover tooltips", "skillTooltips"),
        } },
        { name = "Interaction & Cursor", controls = {
            interaction, cursorKey,
            Checkbox("Wayshrine quest picker", "showWayshrineQuestPicker",
                "Offer quest destinations on the travel screen when the interaction panel and ability bars are enabled."),
            { type = "button", name = "Reset interaction panel position", disabled = ModeLocksLayout,
                func = function() SetOption("interactionPosition", nil) end },
            { type = "button", name = "Reset Cursor Key position", disabled = ModeLocksLayout,
                func = function() SetOption("cursorKeyPosition", nil) end },
        } },
        { name = "QuickSlots & Potions", controls = {
            Checkbox("Potions and quickslots", "showQuickslots"),
            { type = "header", name = "Slots on screen" },
            Checkbox("QuickSlot wheel shortcuts", "showQuickslotWheel"),
            Checkbox("Selected potion or QuickSlot", "showActiveQuickslot"),
            Checkbox("QuickSlot hotkeys", "showQuickslotHotkeys"), Checkbox("QuickSlot item counts", "showQuickslotCount"),
            Checkbox("QuickSlot cooldowns", "showQuickslotCooldowns"), Checkbox("QuickSlot hover tooltips", "quickslotTooltips"),
            Slider("Low QuickSlot item count", "quickslotLowCountWarning", 0, 50,
                "Highlight visible item counts at or below this amount. Zero disables the warning.",
                nil, nil, function() return not settings.showQuickslotCount end),
            { type = "header", name = "Assignments" },
            Checkbox("Lock QuickSlot assignments", "lockQuickslotAssignments",
                "Prevent the HUD picker and dragging from changing assignments. You can still select and use filled slots."),
            SettingsChoice("Opening picker category", "quickslotPickerCategory", pickerChoices, pickerValues,
                "Choose where the assignment picker starts.", function() return settings.lockQuickslotAssignments end),
            { type = "button", name = "Reset QuickSlot bar layout", disabled = ModeLocksLayout,
                func = function()
                    local panels = playerLayout.panels
                    panels:ResetTarget(panels.targets[quickslots.background])
                end },
        } },
        { name = "Party & Companion", controls = {
            { type = "header", name = "Party cards" },
            Checkbox("Party frames", "showGroup"),
            SettingsChoice("Party members to show", "groupMemberVisibility",
                {"Everyone", "Online only", "Same area or instance"}, {"all", "online", "area"},
                "Filter the HUD party cards while keeping your ESO group membership."),
            Checkbox("Show my own party card", "showOwnGroupCard"),
            SettingsChoice("Party card order", "groupMemberSort", {"ESO order", "Leader first", "Tank, healer, damage", "Name A–Z"},
                {"eso", "leader", "role", "name"}, "Name order follows the name format you select."),
            SettingsChoice("Party member names", "groupNameFormat", {"Character names", "Account names"}, {"character", "account"}),
            Checkbox("Group member classes", "showGroupClasses"),
            Checkbox("Group member roles", "showGroupRoles", "Shows the name and icon of the role selected in ESO for each group member."),
            Checkbox("Group buffs reported by ESO", "showGroupBuffs"),
            Checkbox("Group shield bars", "showGroupShield"),
            Checkbox("Maximum group health", "groupMax"), Checkbox("Group health percentages", "groupPercent"),
            { type = "header", name = "Party card actions" },
            Checkbox("Show group travel buttons", "showGroupTravel"),
            Checkbox("Show Leave, Kick and Vote Kick buttons", "showGroupManagement",
                "Control the group-management shortcuts on the party cards. ESO's group menu still offers the available actions."),
            { type = "header", name = "Companion card" },
            Checkbox("Companion frame", "showCompanion", "Show your companion independently of the party frames.", true),
            Checkbox("Companion buffs reported by ESO", "showCompanionBuffs"),
            Checkbox("Companion health percentage", "showCompanionPercent", nil, true),
            Checkbox("Companion maximum health", "showCompanionMaxHealth", nil, false),
            Checkbox("Show companion while away", "showAwayCompanion", "Keep the companion card visible while your companion is unavailable."),
            Checkbox("Companion shield bar", "showCompanionShield",
                "Show shields on the regular companion card. Geurtsy Mode keeps its combat shield meter."),
            { type = "header", name = "Party low health alerts" },
            Checkbox("Low health alerts", "groupHealthAlerts", "Enlarge and pulse group frames below the health threshold."),
            Slider("Low health alert threshold (%)", "groupHealthAlertThreshold", 1, 100,
                "Group frames grow and pulse when the member's health falls below this percentage."),
            {
                type = "button", name = "Preview alert", reference = GROUP_PREVIEW_BUTTON,
                tooltip = "Watch a sample party member drop below the chosen health threshold.",
                disabled = function() return not settings.groupHealthAlerts end,
                func = ToggleGroupPreview,
            },
            { type = "custom", minHeight = 0, maxHeight = 250, createFunc = CreateGroupPreview },
        } },
        { name = "Upkeep Panel", controls = {
            Checkbox("Upkeep panel", "showIndicators", "Food, equipment condition, inventory space and shortcuts."),
            { type = "header", name = "Status readouts" },
            Checkbox("Food and drink status", "showUpkeepFood"),
            Checkbox("Equipment condition", "showUpkeepGear"),
            Checkbox("Backpack capacity", "showUpkeepBackpack"),
            Checkbox("Bank capacity", "showUpkeepBank"),
            { type = "header", name = "Countdown and warnings" },
            Checkbox("Food and drink countdown", "showFoodCountdown", nil, nil, UpkeepReadoutDisabled("showUpkeepFood")),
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
            Checkbox("Eat, Drink and Repair buttons", "showInventoryShortcuts"),
            Checkbox("Reload UI button", "showReloadButton"),
            {
                type = "button", name = "Reset indicator position", disabled = ModeLocksLayout,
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
            Checkbox("Hide the tracker when this view is empty", "hideEmptyQuestTracker"),
            { type = "header", name = "Quest rows" },
            Checkbox("Show quest objectives", "showQuestObjectives"),
            Checkbox("Show quest locations", "showQuestLocation",
                "Show the area or point of interest for each quest."),
            Checkbox("Quest details on hover", "showQuestHoverDetails"),
            Checkbox("Show Travel to Quest buttons", "showQuestTravelButton"),
            Slider("Quest tracker size (%)", "questTrackerScale", 75, 175,
                "Resize the quest tracker and its text independently of the rest of the HUD.", 5),
            {
                type = "button", name = "Reset quest tracker layout", disabled = ModeLocksLayout,
                func = function()
                    playerLayout.panels:ResetTarget(questTracker.layoutTarget)
                end,
            },
            { type = "header", name = "Navigation markers" },
            Checkbox("Hide unfinished quests", "hideUnfinishedQuests",
                "Filter compass and world map quest markers. Focused quests, turn-ins and explicit Show choices stay visible."),
        } },
        { name = "Loot Log", controls = {
            Checkbox("Show Loot Log panel", "showLootLog"),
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
            Checkbox("Items", "recordLootItems"),
            Checkbox("Quest items", "recordLootQuestItems"),
            Checkbox("Currency", "recordLootCurrency"),
            Checkbox("Player XP", "recordLootPlayerXP"),
            Checkbox("Companion XP", "recordLootCompanionXP"),
            Checkbox("Antiquity leads", "recordLootLeads"),
            Checkbox("Collectibles", "recordLootCollectibles"),
            { type = "button", name = "Reset Loot Log layout", disabled = ModeLocksLayout, func = ResetLootLayout },
        } },
        { name = "Chat", controls = {
            { type = "header", name = "Chat window appearance" },
            Checkbox("Matrix chat frame", "showMatrixChat", "Restyles the keyboard chat frame, input box, and active tab when Matrix is selected."),
            Checkbox("Matrix chat font", "showMatrixChatFont", "Uses the resource panel's monospace typeface at your chosen chat text size."),
            Slider("Frame opacity (%)", "chatOpacity", 0, 100, "Sets the opacity of the active Matrix frame and input border."),
            Slider("Idle fade amount (%)", "chatFadeAmount", 0, 100,
                "Dims the Matrix frame, messages, and buttons together when idle. A minimum brightness keeps them visible."),
        } },
        { name = "Appearance", controls = {
            {
                type = "dropdown", name = "HUD theme", default = DEFAULTS.hudTheme,
                choices = {"Matrix", "Woodland", "Dark Woodland"}, choicesValues = {"matrix", "woodland", "dark"},
                getFunc = function() return settings.hudTheme end,
                setFunc = function(value) SetOption("hudTheme", value) end,
            },
            enabled, scale, opacity,
            { type = "header", name = "Defaults" },
            {
                type = "button", name = "Reset ESO Beast UI settings", isDangerous = true,
                warning = "Restore the default ESO Beast UI settings and positions?",
                func = function()
                    for key, value in pairs(DEFAULTS) do
                        if key ~= "lootLogEntries" and key ~= "lootLogLimit" then
                            settings[key] = playerLayout.CopyDefault(value)
                        end
                    end
                    ResetLootLayout()
                    settings.showCompanion, settings.showCompanionPercent, settings.showCompanionMaxHealth = true, true, false
                    settings.interactionPosition, settings.cursorKeyPosition, settings.compassPosition = nil, nil, nil
                    questTracker:Anchor()
                    SetOption("enabled", DEFAULTS.enabled)
                end,
            },
        } },
    }

    local panelScales = {}
    for _, panel in ipairs({
        {"Player attributes", "attributes"}, {"Player buffs", "buffs"}, {"Ability bars", "abilities"},
        {"QuickSlots", "quickslots"}, {"Party frames", "group"}, {"Companion frame", "companion"},
        {"Upkeep panel", "upkeep"}, {"Interaction panel", "interaction"}, {"Cursor Key", "cursor"},
        {"Loot Log", "loot"}, {"Chat frame", "chat"}, {"Compass", "compass"},
    }) do
        local label, key = unpack(panel)
        panelScales[#panelScales + 1] = {
            type = "slider", name = label .. " scale (%)", min = 65, max = 175, step = 1,
            default = math.floor((DEFAULTS.panelScales[key] or 1) * 100 + 0.5),
            tooltip = "Set this panel's size independently of its neighbours.",
            disabled = ModeLocksLayout,
            getFunc = function() return math.floor(playerLayout.panels:Scale(key) * 100 + 0.5) end,
            setFunc = function(value)
                settings.panelScales[key] = value / 100
                ApplySettings()
            end,
        }
    end
    panelScales[#panelScales + 1] = {
        type = "button", name = "Reset individual panel scales", disabled = ModeLocksLayout,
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
            Checkbox("Mundus boons", "showMundusBuffs"),
            Checkbox("ESO Plus membership effect", "showESOPlusBuff"),
            Checkbox("Other effects reported by ESO", "showArtificialPlayerEffects",
                "Include extra effects from ESO's artificial-effect list. Recall and active ESO Plus membership have their own switches."),
            { type = "header", name = "Bar layout and timers" },
            Slider("Player buff icons per row", "playerBuffColumns", 4, 12),
            Slider("Maximum player buff rows", "playerBuffRows", 1, 2),
            SettingsChoice("Player buff row alignment", "playerBuffAlignment", {"Left", "Centered", "Right"},
                {"left", "center", "right"}),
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
            Checkbox("Buff ability IDs in tooltips", "showBuffAbilityIds"),
        } },
        { name = "Ability Bars", controls = {
            { type = "header", name = "Counters and tiles" },
            Checkbox("Show tenths of a second below 3 seconds", "skillTimerTenths", nil, nil,
                function() return not (settings.showSkillDurations or settings.showSkillCooldowns) end),
            Checkbox("Include global ability cooldowns", "showGlobalSkillCooldown", nil, nil,
                function() return not settings.showSkillCooldowns end),
            Checkbox("Keep timed abilities bright on the inactive bar", "keepTimedBackBarBright"),
            Slider("Active effect icon size (%)", "skillActiveIconScale", 60, 100, nil, 5, nil,
                function() return not settings.animateSkillTiles end),
            Slider("Expiry pulse icon size (%)", "skillExpiryIconScale", 100, 175, nil, 5, nil,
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
            CombatVisibility("Expiry alert combat visibility", "skillExpiryCombatVisibility"),
            SettingsChoice("Floating alert position", "skillExpiryAlertPosition",
                {"Above player HUD", "Top of screen"}, {"hud", "top"}),
            Slider("Floating ability alert size (%)", "skillExpiryAlertSize", 75, 200,
                "Scales the whole floating alert, including its icon, text and hotkey."),
            Slider("Floating alert display time (seconds)", "skillExpiryAlertSeconds", 0.5, 5, nil, 0.5, 1),
            Slider("Maximum visible expiry alerts", "skillExpiryAlertLimit", 1, 6),
            Checkbox("Show the ability hotkey on alerts", "showSkillAlertHotkey"),
            Checkbox("Show the expired effect's duration", "showSkillAlertElapsed"),
        } },
        { name = "QuickSlots", controls = {
            { type = "header", name = "Bar details" },
            Checkbox("Highlight the selected slot on the wheel", "highlightSelectedQuickslot", nil, nil,
                function() return not settings.showQuickslotWheel end),
            Checkbox("Show a plus on empty QuickSlots", "showEmptyQuickslotHint", nil, nil,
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
                {"Name A–Z", "Name Z–A", "Largest item stacks first"}, {"ascending", "descending", "stack"}),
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
                "Choose how many cards stack before starting the next column. A companion in the stack uses one row."),
            Checkbox("Show the party count heading", "showGroupHeading"),
            Checkbox("Show player levels and Champion Points", "showGroupLevels"),
            Checkbox("Mark the party leader", "showGroupLeaderMark"),
            SettingsChoice("Companion position in the stack", "companionPlacement", {"Before party cards", "After party cards"},
                {"first", "last"}, nil, function() return not settings.showCompanion end),
            { type = "header", name = "Alert details" },
            Checkbox("Alert for defeated party members", "alertDefeatedGroupMembers", nil, nil,
                function() return not settings.groupHealthAlerts end),
            Slider("Low health frame growth (%)", "groupHealthAlertGrowth", 0, 50,
                "Increases the frame's width and height by this percentage during an alert."),
            Slider("Low health flash speed (%)", "groupHealthAlertFlashSpeed", 0, 200,
                "Higher values pulse faster. Zero keeps the highlight steady."),
            ColorPicker("Low health flash colour", "groupHealthAlertColor", "Sets the border colour and background tint during a low health alert."),
            { type = "header", name = "Party and companion buffs" },
            Checkbox("Include permanent buffs on party and companion cards", "showGroupPermanentBuffs"),
            Checkbox("Show buff countdowns on party and companion cards", "showGroupBuffTimers"),
            Checkbox("Show buff stack counts on party and companion cards", "showGroupBuffStacks"),
            Checkbox("Show buff hover tooltips on party and companion cards", "groupBuffTooltips"),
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
            Checkbox("Show Matrix readout dividers", "showUpkeepDividers", nil, nil, function()
                return not settings.showIndicators or activePalette ~= THEMES.matrix
            end),
            { type = "header", name = "Warnings" },
            Checkbox("Highlight missing food or drink", "warnMissingFood",
                "Highlight the food status and pulse Eat or Drink in the Warning Panel."),
            Slider("Low bank space warning (free slots)", "lowBankSpaceWarning", 0, 50,
                "Highlight bank capacity when free slots reach this number. Zero disables the warning.",
                nil, nil, UpkeepReadoutDisabled("showUpkeepBank")),
            { type = "header", name = "Inventory shortcut buttons" },
            Checkbox("Show Eat button", "showEatShortcut", nil, nil, UpkeepReadoutDisabled("showInventoryShortcuts")),
            Checkbox("Show Drink button", "showDrinkShortcut", nil, nil, UpkeepReadoutDisabled("showInventoryShortcuts")),
            Checkbox("Show Repair button", "showRepairShortcut", nil, nil, UpkeepReadoutDisabled("showInventoryShortcuts")),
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
            Checkbox("Show Track and Untrack buttons", "showQuestTrackButton"),
            Checkbox("Show per-quest marker buttons", "showQuestPinsButton"),
            Checkbox("Show journal Details buttons", "showQuestDetailsButton"),
            Checkbox("Show Abandon buttons", "showQuestAbandonButton"),
            { type = "header", name = "Tracker footer" },
            Checkbox("Show unfinished quest marker toggle", "showQuestMarkerFilterButton"),
            Checkbox("Show quest view toggle", "showQuestViewButton"),
        } },
        { name = "Quest marker colours", controls = {
            ColorPicker("Tracked quest marker colour", "trackedQuestMarkerColor",
                "Changes tracked quest colours when the ESOBeast Minimap is disabled.", questTracker.UsesFixedQuestReticles),
            ColorPicker("Untracked quest marker colour", "untrackedQuestMarkerColor",
                "Changes untracked turn-in colours when the ESOBeast Minimap is disabled.", questTracker.UsesFixedQuestReticles),
            ColorPicker("Unfinished quest marker colour", "unfinishedQuestMarkerColor",
                "Changes untracked objective colours when the ESOBeast Minimap is disabled.", questTracker.UsesFixedQuestReticles),
        } },
        { name = "Interaction panel", controls = {
            Slider("Crosshair horizontal offset", "interactionOffsetX", -300, 300,
                "Shifts the default Near the crosshair position. Reset the interaction panel position to clear a dragged position."),
            Slider("Crosshair vertical offset", "interactionOffsetY", -300, 300,
                "Shifts the default Near the crosshair position. Reset the interaction panel position to clear a dragged position."),
        } },
        { name = "Chat frame padding", controls = {
            Slider("Top padding", "chatTopPadding", 0, 32, "Adds room above the chat tabs."),
            Slider("Side padding", "chatSidePadding", 0, 32, "Adds room at the left and right edges."),
            Slider("Bottom padding", "chatBottomPadding", 0, 32, "Adds room below the chat input."),
        } },
        { name = "Loot Log", controls = {
            { type = "dropdown", name = "History sort order", settingKey = "lootHistoryOrder", default = DEFAULTS.lootHistoryOrder,
                choices = {"Newest first", "Oldest first"}, choicesValues = {"newest", "oldest"},
                getFunc = function() return settings.lootHistoryOrder end,
                setFunc = function(value) SetOption("lootHistoryOrder", value) end },
            Checkbox("Jump to new matching rewards", "lootFollowNewRewards",
                "Scroll to each newly recorded reward that matches the current view."),
            Checkbox("Show filter button on Loot Log", "showLootHistoryFilter"),
            Checkbox("Show reward icons", "showLootIcons"),
            Checkbox("Show reward tooltips", "showLootTooltips"),
            Checkbox("Show character and zone in reward tooltips", "showLootTooltipContext", nil, nil,
                function() return not settings.showLootTooltips end),
            Checkbox("Show date and time in reward tooltips", "showLootTooltipTimestamp", nil, nil,
                function() return not settings.showLootTooltips end),
            { type = "header", name = "New rewards" },
            Checkbox("Pulse on new rewards", "lootLogPulse"),
            Slider("Highlight new rewards (seconds)", "lootLogHighlightSeconds", 0, 60,
                "Zero disables the recent reward highlight."),
        } },
        { name = "Panel layout", controls = {
            Slider("Player HUD width (%)", "playerWidth", 100, 150),
            Slider("Player HUD height (%)", "playerHeight", 100, 150),
            Slider("Group frame width (%)", "groupWidth", 100, 150),
            Slider("Group frame height (%)", "groupHeight", 100, 150),
            { type = "header", name = "HUD placement" },
            Slider("Player distance from bottom", "playerBottom", DEFAULTS.playerBottom, 380),
            Slider("Group distance from left", "groupLeft", 0, 550), Slider("Group distance from top", "groupTop", 35, 360),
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
        layoutControls[#layoutControls + 1] = Slider(section.name .. " horizontal", section.x, -1400, 1400)
        layoutControls[#layoutControls + 1] = Slider(section.name .. " vertical", section.y, -900, 900)
    end
    for _, control in ipairs(layoutControls) do
        if control.type == "slider" then control.disabled = ModeLocksLayout end
    end
    layoutControls[#layoutControls + 1] = {
        type = "button", name = "Reset section positions", disabled = ModeLocksLayout,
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
        func = function() playerLayout:OpenSettings() end,
    }
    local panelName = ADDON .. "Settings"
    menu:RegisterAddonPanel(panelName, {
        type = "panel", name = "Geurts ESO Beast", displayName = "|c62FFA6Geurts|r ESO Beast",
        keywords = "Geurts ESO Beast UI Matrix Woodland HUD settings",
    })
    menu:RegisterOptionControls(panelName, {shortcut})
    GeurtsSettingsMenu.Register(ADDON, {{
        type = shortcut.type, name = shortcut.name, func = shortcut.func,
    }})
end

local function OnSlashCommand(arguments)
    local command = (arguments or ""):match("^%s*(%S*)"):lower()
    if command == "on" or command == "off" then
        SetOption("enabled", command == "on")
        d(DISPLAY_NAME .. (settings.enabled and " enabled." or " disabled."))
    elseif command == "geurtsy" then
        SetOption("geurtsyMode", not settings.geurtsyMode)
        d("Geurtsy Mode " .. (settings.geurtsyMode and "enabled." or "disabled."))
    elseif THEMES[command] then
        SetOption("hudTheme", command)
        local names = { matrix = "Matrix", woodland = "Woodland", dark = "Dark Woodland" }
        d(DISPLAY_NAME .. " theme: " .. names[command])
    elseif not playerLayout:OpenSettings() then
        d(DISPLAY_NAME .. " commands: /esobeast on, off, geurtsy, matrix, woodland, dark. LibAddonMenu is required for the settings panel.")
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
    defaults.playerSectionOrder = nil
    local partyBuffSettings = {
        showGroupPermanentBuffs = "showPermanentBuffs", showGroupBuffTimers = "showBuffTimers",
        showGroupBuffStacks = "showBuffStacks", groupBuffTooltips = "buffTooltips",
    }
    for key in pairs(partyBuffSettings) do defaults[key] = nil end
    settings = ZO_SavedVars:NewAccountWide("GeurtsWoodlandHUDSavedVariables", 1, nil, defaults)
    playerLayout.MigrateSectionOrder()
    questTracker.MigrateView(settings)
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
        if not hasFocus then playerLayout:SetFreeLookFov(false) end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_GAME_CAMERA_UI_MODE_CHANGED, function()
        if IsGameCameraUIModeActive() then playerLayout:SetFreeLookFov(false) end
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
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_POWER_UPDATE, alertResize.OnPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, PLAYER)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_RETICLE_TARGET_CHANGED, function()
        indicatorLayout.target:Refresh(GetFrameTimeSeconds(), true)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, function(_, changed)
        if changed and ticking and playerLayout:AbilitiesVisible() then Refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_MOUNTED_STATE_CHANGED, function()
        if ticking and playerLayout:IsMode() then Refresh() end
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
        ZO_CreateStringId("SI_BINDING_NAME_GEURTS_WOODLAND_" .. shortcut.id, shortcut.name)
    end
end
playerLayout:RegisterShortcutNames()

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, OnLoaded)
