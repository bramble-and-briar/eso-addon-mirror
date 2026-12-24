-- ============================================================================
-- Aeternal Group Tools
-- Remplacement complet du HUD de groupe (Console / Gamepad uniquement)
-- Optimisé pour Cyrodiil : zéro création/suppression de contrôles ou de tables
-- en combat, pré-allocation totale au chargement, caches bornés et diffing UI.
-- ============================================================================

local ADDON_NAME = "AeternalGroupTools"
local MAX_GROUP_SLOTS = 12
local SLOTS_PER_COLUMN = 6
local MAX_CUSTOM_TRACKERS = 6
local MAX_SCREEN_ALERTS = 4
local BORDER_SIZE = 3
local ZONE_CHECK_TICK_DIVISOR = 8 -- 8 * 250 ms = vérification des zones toutes les 2 s

-- Détection automatique de la langue française du client ESO
local IS_FR = (GetCVar and GetCVar("language.2") == "fr") or false
local function T(en, fr)
    return IS_FR and fr or en
end

-- Chaînes HUD pré-résolues au chargement (zéro branchement de traduction en combat)
local STR = {
    ULTS_READY    = T("Ults Ready: %d/%d", "Ultis prêts : %d/%d"),
    LEADER_CRIT   = T("Leader Crit HP", "Chef PV Crit"),
    HEALER_CRIT   = T("Healer Crit HP", "Healer PV Crit"),
    SHIELDER_CRIT = T("Shielder Crit HP", "Shielder PV Crit"),
    TANK_CRIT     = T("Tank Crit HP", "Tank PV Crit"),
    DD_CRIT       = T("DD Crit HP", "DD PV Crit"),
    IN_COMBAT     = T("In Combat", "En combat"),
    NOT_IN_COMBAT = T("Not in Combat", "Hors combat"),
    OFFLINE       = T("OFF", "HORS"),
    DEAD          = T("DEAD", "MORT"),
    REZ           = "REZ",
    ACCEPT        = T("ACCEPT", "ACCEPTER"),
    ULT_FALLBACK  = T("Ult ", "Ulti "),
}

local AeternalGroupTools = {
    name = ADDON_NAME,
    version = "2.1.2",
    mainInterval = 250,         -- Suivi rez / mort / zone : 4 Hz (zone vérifiée à 0.5 Hz)
    pulseInterval = 50,         -- Pulsation fluide des alertes critiques : 20 Hz (uniquement si active)
    loop3DInterval = 16,        -- Mise à jour fluide des éléments 3D (~60 Hz)
    campInterval = 100,         -- Suivi de la portée des camps sur la carte (10 Hz, uniquement si slotté en Cyro)
    previewMode = false,
    previewMarkerOnSelf = false,
    testBeamRole = "Off",       -- "Off", "Leader", "Healer", "Tank / Shielder", "DD", "Dead"
    mainLoopActive = false,
    pulseLoopActive = false,
    loop3DActive = false,
    campLoopActive = false,
    campPinRegistered = false,
    campPinPlaced = false,
    forwardCampSlotted = false,
    playerAlliance = 0,
    lastCampX = -1,
    lastCampY = -1,
    rosterDebounceActive = false,
    zoneCheckCounter = 0,
    groupActiveCount = 0,
    leaderUnitTag = nil,
    playerGroupTag = nil,
    playerZone = "",
    inCombat = false,
    lgcs = nil,
    groupResources = nil,
    lgbHandler = nil,
    lamPanel = nil,
    activeBarProtocol = nil,
    barSyncPending = false,
    hookedScenes = {},
    slotsUI = {},
    slotData = {},
    customTrackersUI = {},
    screenAlertsUI = {},
    beams3D = {},
    testBeam3D = nil,
    summaryUI = nil,
    customRootUI = nil,
    combatUI = nil,
    marker3D = nil,
    ground3D = nil,
}
_G.AeternalGroupTools = AeternalGroupTools

-- Espaces de noms locaux pour rester largement sous la limite des 200 locales Lua 5.1
-- (les callbacks enregistrés sont passés par référence directe : zéro surcoût en combat)
local UI = {}
local Camp = {}
local Events = {}

-- Raccourcis locaux pour limiter les recherches globales dans les boucles
local math_floor = math.floor
local math_min = math.min
local math_max = math.max
local math_abs = math.abs
local math_pi = math.pi
local math_atan2 = math.atan2
local string_format = string.format
local string_sub = string.sub
local tonumber = tonumber
local tostring = tostring
local type = type
local pcall = pcall

local GetFrameTimeMilliseconds = GetFrameTimeMilliseconds
local GetGroupUnitTagByIndex = GetGroupUnitTagByIndex
local GetGroupIndexByUnitTag = GetGroupIndexByUnitTag
local GetGroupLeaderUnitTag = GetGroupLeaderUnitTag
local GetGroupMemberSelectedRole = GetGroupMemberSelectedRole
local GetUnitName = GetUnitName
local GetUnitDisplayName = GetUnitDisplayName
local GetUnitClassId = GetUnitClassId
local GetUnitAlliance = GetUnitAlliance
local GetUnitPower = GetUnitPower
local GetUnitZone = GetUnitZone
local GetUnitRawWorldPosition = GetUnitRawWorldPosition
local GetUnitAttributeVisualizerEffectInfo = GetUnitAttributeVisualizerEffectInfo
local GetActiveWeaponPairInfo = GetActiveWeaponPairInfo
local GetCurrentQuickslot = GetCurrentQuickslot
local GetSlotTexture = GetSlotTexture
local GetSlotBoundId = GetSlotBoundId
local GetAbilityCost = GetAbilityCost
local GetAbilityIcon = GetAbilityIcon
local GetMapType = GetMapType
local GetMapFilterType = GetMapFilterType
local GetMapPlayerPosition = GetMapPlayerPosition
local GetPlayerCameraHeading = GetPlayerCameraHeading
local GetCameraForward = GetCameraForward
local WorldPositionToGuiRender3DPosition = WorldPositionToGuiRender3DPosition
local GuiRender3DPositionToWorldPosition = GuiRender3DPositionToWorldPosition
local DoesUnitExist = DoesUnitExist
local AreUnitsEqual = AreUnitsEqual
local IsUnitGrouped = IsUnitGrouped
local IsUnitGroupLeader = IsUnitGroupLeader
local IsUnitOnline = IsUnitOnline
local IsUnitDead = IsUnitDead
local IsUnitInCombat = IsUnitInCombat
local IsUnitBeingResurrected = IsUnitBeingResurrected
local DoesUnitHaveResurrectPending = DoesUnitHaveResurrectPending
local IsUnitInGroupSupportRange = IsUnitInGroupSupportRange
local IsUnitInDungeon = IsUnitInDungeon
local IsInCyrodiil = IsInCyrodiil
local IsInAvAZone = IsInAvAZone
local IsActiveWorldBattleground = IsActiveWorldBattleground
local IsReticleHidden = IsReticleHidden
local ZO_ShouldPreferUserId = ZO_ShouldPreferUserId
local ZO_ClearTable = ZO_ClearTable
local zo_distance3D = zo_distance3D
local zo_atan2 = zo_atan2
local zo_sqrt = zo_sqrt

-- Constantes de combat et de rôles ESO
local MECHANIC_HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or 1
local MECHANIC_MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA or 2
local MECHANIC_STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA or 4
local MECHANIC_ULTIMATE = COMBAT_MECHANIC_FLAGS_ULTIMATE or 8
local ULT_SLOT_INDEX = (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1
local ROLE_NONE = LFG_ROLE_INVALID or 0
local ROLE_DPS = LFG_ROLE_DPS or 1
local ROLE_TANK = LFG_ROLE_TANK or 2
local ROLE_HEAL = LFG_ROLE_HEAL or 4
local WEAPON_PAIR_BACKUP = ACTIVE_WEAPON_PAIR_BACKUP or 2

-- Construit un mapping bidirectionnel valeur interne <-> libellé traduit (préserve les SavedVariables)
local function MakeMappedChoices(entries)
    local choices = {}
    local toLabel = {}
    local toValue = {}
    for i = 1, #entries do
        local item = entries[i]
        local val = item[1]
        local lbl = IS_FR and item[3] or item[2]
        choices[i] = lbl
        toLabel[val] = lbl
        toValue[lbl] = val
    end
    return { choices = choices, toLabel = toLabel, toValue = toValue }
end

-- Table regroupée des constantes statiques, identifiants de boucles, textures et choix LAM2 traduits
local CFG = {
    MAIN_LOOP_NAME       = "AeternalGroupToolsMainLoop",
    PULSE_LOOP_NAME      = "AeternalGroupToolsPulseLoop",
    LOOP_3D_NAME         = "AeternalGroupTools3DLoop",
    CAMP_LOOP_NAME       = "AeternalGroupToolsCampPreviewLoop",
    ROSTER_DEBOUNCE_NAME = "AeternalGroupToolsRosterDebounce",

    -- Identifiant du micro-protocole LibGroupBroadcast (barre active + synchro)
    -- Plage < 255 hors LibGroupResources (10-11), LGCS (20-25) et Artaeum (90-92)
    PROTOCOL_ID_ACTIVE_BAR = 249,

    TEX_BLANK  = "/esoui/art/icons/heraldrycrests_misc_blank_01.dds",
    TEX_LEADER = "esoui/art/unitframes/gamepad/gp_group_leader.dds",
    TEX_BEAM   = "AeternalGroupTools/indicator/beam.dds",

    -- Configuration du cercle de portée des camps avancés en Cyrodiil (via LibMapPins)
    CAMP_PIN_TYPE = "AGT_ForwardCampPreview",
    CAMP_RADIUS   = 0.026000000536442,
    CAMP_PIN_DATA = {
        level = 110,
        texture = nil,
        size = 0,
        grayscale = false,
        insetX = 0,
        insetY = 0,
        minSize = 0,
        showsPinAndArea = true,
        isAnimated = false,
    },
    FORWARD_CAMP_TEXTURES = {
        [ALLIANCE_ALDMERI_DOMINION]    = "/esoui/art/icons/ava_siege_ui_006.dds",
        [ALLIANCE_EBONHEART_PACT]      = "/esoui/art/icons/ava_siege_ui_008.dds",
        [ALLIANCE_DAGGERFALL_COVENANT] = "/esoui/art/icons/ava_siege_ui_007.dds",
    },

    ROLE_ICONS = {
        [ROLE_DPS]  = "esoui/art/lfg/gamepad/lfg_roleicon_dps.dds",
        [ROLE_TANK] = "esoui/art/lfg/gamepad/lfg_roleicon_tank.dds",
        [ROLE_HEAL] = "esoui/art/lfg/gamepad/lfg_roleicon_healer.dds",
    },

    CLASS_ICONS = {
        [1]   = "esoui/art/icons/class/gamepad/gp_class_dragonknight.dds",
        [2]   = "esoui/art/icons/class/gamepad/gp_class_sorcerer.dds",
        [3]   = "esoui/art/icons/class/gamepad/gp_class_nightblade.dds",
        [4]   = "esoui/art/icons/class/gamepad/gp_class_warden.dds",
        [5]   = "esoui/art/icons/class/gamepad/gp_class_necromancer.dds",
        [6]   = "esoui/art/icons/class/gamepad/gp_class_templar.dds",
        [117] = "esoui/art/icons/class/gamepad/gp_class_arcanist.dds",
        [0]   = "/esoui/art/icons/heraldrycrests_misc_blank_01.dds",
    },

    MARKER_TEXTURES = {
        ["Arrow"]      = "AeternalGroupTools/indicator/arrow.dds",
        ["Glow Arrow"] = "AeternalGroupTools/indicator/glow_arrow.dds",
    },

    GROUND_TEXTURES = {
        ["Arrow"]      = "AeternalGroupTools/indicator/ground_arrow.dds",
        ["Glow Arrow"] = "AeternalGroupTools/indicator/ground_glow_arrow.dds",
    },

    HUD_SCENE_NAMES = {
        "gamepad_hud_scene",
        "gamepad_hud",
        "hud",
        "battleground_scoreboard",
    },

    fontMapping = {
        ["Gamepad Medium"]   = "$(GAMEPAD_MEDIUM_FONT)",
        ["Gamepad Bold"]     = "$(GAMEPAD_BOLD_FONT)",
        ["Medium (Default)"] = "$(MEDIUM_FONT)",
        ["Bold"]             = "$(BOLD_FONT)",
        ["Antique"]          = "$(ANTIQUE_FONT)",
        ["Stone Tablet"]     = "$(STONE_TABLET_FONT)",
        ["Chat Font"]        = "$(CHAT_FONT)",
    },

    styleMapping = {
        ["Outline"]           = "outline",
        ["Thick Soft Shadow"] = "soft-shadow-thick",
        ["Thin Soft Shadow"]  = "soft-shadow-thin",
        ["Drop Shadow"]       = "shadow",
        ["None"]              = "",
    },

    fontMap = MakeMappedChoices({
        { "Gamepad Medium",   "Gamepad Medium",   "Gamepad Moyen" },
        { "Gamepad Bold",     "Gamepad Bold",     "Gamepad Gras" },
        { "Medium (Default)", "Medium (Default)", "Moyen (Défaut)" },
        { "Bold",             "Bold",             "Gras" },
        { "Antique",          "Antique",          "Antique" },
        { "Stone Tablet",     "Stone Tablet",     "Tablette de pierre" },
        { "Chat Font",        "Chat Font",        "Police du chat" },
    }),

    styleMap = MakeMappedChoices({
        { "Outline",           "Outline",           "Contour" },
        { "Thick Soft Shadow", "Thick Soft Shadow", "Ombre douce épaisse" },
        { "Thin Soft Shadow",  "Thin Soft Shadow",  "Ombre douce fine" },
        { "Drop Shadow",       "Drop Shadow",       "Ombre portée" },
        { "None",              "None",              "Aucun" },
    }),

    borderPosMap = MakeMappedChoices({
        { "Left",         "Left",         "Gauche" },
        { "Right",        "Right",        "Droite" },
        { "Left & Right", "Left & Right", "Gauche & Droite" },
        { "Bottom",       "Bottom",       "Bas" },
        { "Top",          "Top",          "Haut" },
        { "Bottom & Top", "Bottom & Top", "Bas & Haut" },
        { "Hidden",       "Hidden",       "Masqué" },
    }),

    infoValueMap = MakeMappedChoices({
        { "Health Percent",         "Health Percent",         "Pourcentage de vie" },
        { "Health (Current / Max)", "Health (Current / Max)", "Vie (Actuelle / Max)" },
        { "Ult Percent",            "Ult Percent",            "Pourcentage d'ultime" },
        { "Ult Points",             "Ult Points",             "Points d'ultime" },
        { "Hidden",                 "Hidden",                 "Masqué" },
    }),

    groupLayoutMap = MakeMappedChoices({
        { "2 Columns (2x6)", "2 Columns (2x6)", "2 colonnes (2x6)" },
        { "1 Column (1x12)", "1 Column (1x12)", "1 colonne (1x12)" },
    }),

    tankLabelChoices = { "Tank", "Shielder" },

    trackerLayoutMap = MakeMappedChoices({
        { "Horizontal", "Horizontal", "Horizontal" },
        { "Vertical",   "Vertical",   "Vertical" },
    }),

    markerStyleMap = MakeMappedChoices({
        { "Arrow",      "Arrow",      "Flèche" },
        { "Glow Arrow", "Glow Arrow", "Flèche lumineuse" },
    }),

    alertModeMap = MakeMappedChoices({
        { "Text + Beam", "Text + Beam", "Texte + Rayon" },
        { "Beam",        "Beam",        "Rayon" },
        { "Text",        "Text",        "Texte" },
        { "None",        "None",        "Aucun" },
    }),

    testBeamMap = MakeMappedChoices({
        { "Off",             "Off",             "Désactivé" },
        { "Leader",          "Leader",          "Chef de groupe" },
        { "Healer",          "Healer",          "Healer" },
        { "Tank / Shielder", "Tank / Shielder", "Tank / Shielder" },
        { "DD",              "DD",              "DD" },
        { "Dead",            "Dead",            "Mort" },
    }),
}

-- Table regroupée des caches bornés et tampons réutilisables (zéro allocation en combat)
local CACHE = {
    groupUnitTags = {},
    tagToSlotIndex = {},
    suppressedControls = {},
    memberBarStateByName = {},
    zeroCostUltFallbackCost = {},
    reusableBarPayload = { isBackbar = false, requestSync = false },
    reusableSortOrder = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 },
    ultIconCache = { [0] = CFG.TEX_BLANK },
    pctStrCache = {},
    numStrCache = {},
    distStrCache = {},
}

for i = 1, MAX_GROUP_SLOTS do
    local tag = "group" .. i
    CACHE.groupUnitTags[i] = tag
    CACHE.tagToSlotIndex[tag] = i
end
for i = 0, 500 do
    CACHE.numStrCache[i] = tostring(i)
    CACHE.distStrCache[i] = tostring(i) .. "m"
end
for i = 0, 100 do
    CACHE.pctStrCache[i] = tostring(i) .. "%"
end

-- Données pré-allouées pour le Mode Preview (12 membres fictifs représentatifs)
local PREVIEW_MEMBERS = {
    { name = "@CrownLead",   role = ROLE_TANK, classId = 1,   isLeader = true,  hp = 38000, hpMax = 40000, shield = 11000, trauma = 0,     mag = 0.72, stam = 0.85, ultVal = 250, u1 = 1001, c1 = 200, u2 = 1002, c2 = 250, back = false, i1 = "/esoui/art/icons/ability_warrior_010.dds",             i2 = "/esoui/art/icons/ability_templar_sun_shield.dds",         online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@MainHeal",    role = ROLE_HEAL, classId = 4,   isLeader = false, hp = 9500,  hpMax = 32000, shield = 0,     trauma = 6000,  mag = 0.48, stam = 0.60, ultVal = 220, u1 = 1003, c1 = 200, u2 = 1002, c2 = 250, back = false, i1 = "/esoui/art/icons/ability_healer_018.dds",              i2 = "/esoui/art/icons/ability_restorationstaff_001.dds",       online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@OffHeal",     role = ROLE_HEAL, classId = 6,   isLeader = false, hp = 31000, hpMax = 31000, shield = 6500,  trauma = 0,     mag = 0.82, stam = 0.74, ultVal = 210, u1 = 1003, c1 = 200, u2 = 1004, c2 = 175, back = true,  i1 = "/esoui/art/icons/ability_healer_018.dds",              i2 = "/esoui/art/icons/ability_warden_001.dds",                 online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@BomberDD",    role = ROLE_DPS,  classId = 3,   isLeader = false, hp = 28000, hpMax = 28000, shield = 0,     trauma = 0,     mag = 0.90, stam = 0.65, ultVal = 260, u1 = 1005, c1 = 200, u2 = 1001, c2 = 175, back = false, i1 = "/esoui/art/icons/ability_mage_065.dds",                i2 = "/esoui/art/icons/ability_sorcerer_thunderous_strike.dds", online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@NegateSorc",  role = ROLE_DPS,  classId = 2,   isLeader = false, hp = 24000, hpMax = 29000, shield = 9000,  trauma = 0,     mag = 0.64, stam = 0.50, ultVal = 250, u1 = 1006, c1 = 250, u2 = 1005, c2 = 200, back = false, i1 = "/esoui/art/icons/ability_sorcerer_thunderous_strike.dds", i2 = "/esoui/art/icons/ability_mage_065.dds",                 online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@BrawlerDK",   role = ROLE_DPS,  classId = 1,   isLeader = false, hp = 9000,  hpMax = 32000, shield = 0,     trauma = 4500,  mag = 0.35, stam = 0.88, ultVal = 185, u1 = 1007, c1 = 200, u2 = 1001, c2 = 175, back = true,  i1 = "/esoui/art/icons/ability_dragonknight_004.dds",        i2 = "/esoui/art/icons/ability_warrior_010.dds",                online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@ShieldTank",  role = ROLE_TANK, classId = 117, isLeader = false, hp = 11000, hpMax = 38000, shield = 12000, trauma = 0,     mag = 0.60, stam = 0.70, ultVal = 250, u1 = 1002, c1 = 250, u2 = 1007, c2 = 200, back = false, i1 = "/esoui/art/icons/ability_templar_sun_shield.dds",      i2 = "/esoui/art/icons/ability_dragonknight_004.dds",           online = true,  dead = false, rez = 0, inRange = true,  sameZone = true },
    { name = "@ColossusNec", role = ROLE_DPS,  classId = 5,   isLeader = false, hp = 0,     hpMax = 30000, shield = 0,     trauma = 0,     mag = 0.20, stam = 0.15, ultVal = 225, u1 = 1005, c1 = 225, u2 = 1004, c2 = 175, back = false, i1 = "/esoui/art/icons/ability_mage_065.dds",                i2 = "/esoui/art/icons/ability_warden_001.dds",                 online = true,  dead = true,  rez = 0, inRange = true,  sameZone = true },
    { name = "@RezInProg",   role = ROLE_DPS,  classId = 4,   isLeader = false, hp = 0,     hpMax = 29000, shield = 0,     trauma = 0,     mag = 0.40, stam = 0.30, ultVal = 90,  u1 = 1004, c1 = 175, u2 = 1005, c2 = 200, back = false, i1 = "/esoui/art/icons/ability_warden_001.dds",              i2 = "/esoui/art/icons/ability_mage_065.dds",                   online = true,  dead = true,  rez = 1, inRange = true,  sameZone = true },
    { name = "@RezPending",  role = ROLE_DPS,  classId = 6,   isLeader = false, hp = 0,     hpMax = 30000, shield = 0,     trauma = 0,     mag = 0.55, stam = 0.55, ultVal = 205, u1 = 1001, c1 = 200, u2 = 1003, c2 = 200, back = false, i1 = "/esoui/art/icons/ability_warrior_010.dds",             i2 = "/esoui/art/icons/ability_healer_018.dds",                 online = true,  dead = true,  rez = 2, inRange = true,  sameZone = true },
    { name = "@OutOfRange",  role = ROLE_DPS,  classId = 2,   isLeader = false, hp = 27000, hpMax = 28000, shield = 0,     trauma = 0,     mag = 0.78, stam = 0.78, ultVal = 190, u1 = 1006, c1 = 250, u2 = 1001, c2 = 175, back = true,  i1 = "/esoui/art/icons/ability_sorcerer_thunderous_strike.dds", i2 = "/esoui/art/icons/ability_warrior_010.dds",             online = true,  dead = false, rez = 0, inRange = false, sameZone = true },
    { name = "@OfflineGuy",  role = ROLE_DPS,  classId = 3,   isLeader = false, hp = 0,     hpMax = 28000, shield = 0,     trauma = 0,     mag = 0.00, stam = 0.00, ultVal = 0,   u1 = 0,    c1 = 0,   u2 = 0,    c2 = 0,   back = false, i1 = CFG.TEX_BLANK,                                         i2 = CFG.TEX_BLANK,                                             online = false, dead = false, rez = 0, inRange = false, sameZone = false },
}

-- Valeurs par défaut sauvegardées (v3 conservée pour ne pas écraser tes positions actuelles)
local defaults = {
    general = {
        hideBaseUnitFrames = true,
        pvpOnly = false,
        campPreviewEnabled = true,
        outOfRangeAlpha = 0.45,
        otherZoneAlpha = 0.40,
        offlineAlpha = 0.40,
    },
    groupFrame = {
        enabled = true,
        layout = "2 Columns (2x6)",
        x = -805,
        y = -405,
        cardWidth = 240,
        cardHeight = 48,
        resourceHeight = 6,
        colSpacing = 10,
        rowSpacing = 6,
        bgOpacity = 0.9,
        sortByRole = false,
        showMagStam = true,
        showClassIcon = true,
        showRoleIcon = true,
        highlightLeader = true,
        infoUnderMode = "Health Percent",
        infoRightMode = "Ult Percent",
        font = "Gamepad Bold",
        fontSize = 15,
        underFontSize = 14,
        rightFontSize = 17,
        fontStyle = "Outline",
    },
    colors = {
        health = { r = 0.85, g = 0.15, b = 0.15, a = 1 },
        ultReady = { r = 0.15, g = 0.80, b = 0.25, a = 1 },
        shield = { r = 0.75, g = 0.25, b = 0.95, a = 0.75 },
        trauma = { r = 0.65, g = 0.78, b = 0.88, a = 0.80 },
        magicka = { r = 0.15, g = 0.45, b = 0.95, a = 1 },
        stamina = { r = 0.15, g = 0.85, b = 0.25, a = 1 },
        leaderBorder = { r = 1.00, g = 0.82, b = 0.15, a = 1 },
        healthText = { r = 1.00, g = 0.28, b = 0.28, a = 1 },
        ultText = { r = 1.00, g = 1.00, b = 1.00, a = 1 },
    },
    alert = {
        mode = "Text + Beam",
        monitorHealer = true,
        monitorTank = true,
        monitorDD = false,
        monitorLeader = true,
        threshold = 50,
        pulseSpeed = 120,
        color = { r = 1.00, g = 0.20, b = 0.20, a = 1 },
        cardFlashEnabled = true,
        screenAlertEnabled = true,
        screenX = 0,
        screenY = -180,
        screenSpacing = 6,
        screenShowFrame = true,
        screenBgOpacity = 0.8,
        screenBorderPosition = "Left & Right",
        screenFont = "Gamepad Bold",
        screenFontSize = 26,
        screenFontStyle = "Outline",
        screenTextColor = { r = 1.00, g = 0.22, b = 0.22, a = 1 },
        beamPvpOnly = true,
        beamShowDead = true,
        beamWidth = 4.0,
        beamHeight = 60,
        beamOpacity = 1.0,
        beamThroughWalls = false,
        beamColors = {
            leader = { r = 0.72, g = 0.20, b = 1.00, a = 1 },
            healer = { r = 1.00, g = 0.88, b = 0.15, a = 1 },
            tank   = { r = 0.15, g = 0.50, b = 1.00, a = 1 },
            dd     = { r = 1.00, g = 0.48, b = 0.08, a = 1 },
            dead   = { r = 1.00, g = 0.12, b = 0.12, a = 1 },
        },
    },
    ultSummary = {
        enabled = true,
        x = -345,
        y = -580,
        height = 24,
        bgOpacity = 0.9,
        borderPosition = "Left",
        borderColor = { r = 0.95, g = 0.80, b = 0.15, a = 1 },
        font = "Gamepad Bold",
        fontSize = 19,
        fontStyle = "Outline",
        textColor = { r = 1, g = 1, b = 1, a = 1 },
        showDD = true,
        showSupport = true,
        showTank = true,
        tankLabel = "Shielder",
        pushReadyEnabled = true,
        pushReadyThreshold = 5,
        pushReadyColor = { r = 0.20, g = 1.00, b = 0.30, a = 1 },
    },
    customTrackers = {
        enabled = true,
        x = 40,
        y = -530,
        slotWidth = 115,
        slotHeight = 34,
        spacing = 6,
        layout = "Horizontal",
        bgOpacity = 0.9,
        borderPosition = "Left",
        borderColor = { r = 0.25, g = 0.80, b = 0.70, a = 1 },
        font = "Gamepad Bold",
        fontSize = 15,
        fontStyle = "Outline",
        textColor = { r = 1, g = 1, b = 1, a = 1 },
        readyColor = { r = 0.20, g = 0.95, b = 0.30, a = 1 },
        entries = {
            [1] = { enabled = false, abilityId = 0, name = "Negate" },
            [2] = { enabled = false, abilityId = 0, name = "Barrier" },
            [3] = { enabled = false, abilityId = 0, name = "Destro" },
            [4] = { enabled = false, abilityId = 0, name = "Colossus" },
            [5] = { enabled = false, abilityId = 0, name = "Horn" },
            [6] = { enabled = false, abilityId = 0, name = "Nova" },
        },
    },
    leaderMarker = {
        enabled = true,
        pvpOnly = true,
        style = "Glow Arrow",
        color = { r = 0.0, g = 1.0, b = 1.0, a = 0.85 },
        scale = 1.6,
        verticalOffset = 2.4,
        throughWalls = true,
        groundArrowEnabled = true,
        groundStyle = "Glow Arrow",
        groundScale = 0.8,
        groundRadius = 1.2,
        hideGroundWhenClose = true,
        hideGroundDistance = 5,
        showDistanceText = true,
        distanceDynamicColor = true,
    },
    combatIndicator = {
        enabled = true,
        onlyInCombat = false,
        x = 0,
        y = -250,
        showFrame = false,
        bgOpacity = 0.8,
        borderPosition = "Left",
        font = "Gamepad Bold",
        fontSize = 20,
        fontStyle = "Outline",
        inCombatColor = { r = 1.00, g = 0.20, b = 0.20, a = 1 },
        outOfCombatColor = { r = 0.20, g = 0.95, b = 0.25, a = 1 },
    },
    sessionHud = {
        enabled = true,
        x = 0,
        y = -580,
        height = 28,
        bgOpacity = 0.9,
        borderPosition = "Left & Right",
        borderColor = { r = 1.00, g = 0.35, b = 0.00, a = 1 },
        font = "Gamepad Bold",
        fontSize = 18,
        fontStyle = "Outline",
        textColor = { r = 1, g = 1, b = 1, a = 1 },
    },
    sessionState = {
        status = "IDLE", -- "IDLE", "RUNNING", "PAUSED", "ENDED"
        elapsedSec = 0,
        segmentStartTs = 0,
        lastHeartbeatTs = 0,
        totalGroupKills = 0,
        apGained = 0,
        members = {},
        victims = {},
        victimCount = 0,
    },
    localCounters = {
        kb = 0,
        gems = 0,
        ballistas = 0,
    },
}

-- Déclarations anticipées des fonctions chaudes (accès local direct en combat)
local RefreshVisibilityAndLoops
local RefreshAllSlotVisuals
local RefreshSummaryAndCustomTrackers
local Update3DLoopState
local RefreshAlertPulseLoopState
local RefreshScreenAlerts
local RefreshCombatIndicator
local RefreshGroupRoster
local UpdateSlotPositions

-- ============================================================================
-- UTILITAIRES SANS ALLOCATION
-- ============================================================================

local function SetHiddenIfChanged(ctrl, hidden)
    if ctrl and ctrl:IsControlHidden() ~= hidden then
        ctrl:SetHidden(hidden)
    end
end

local function GetRGBA(c, defR, defG, defB, defA)
    if type(c) ~= "table" then
        return defR or 1, defG or 1, defB or 1, defA or 1
    end
    return c.r or c[1] or defR or 1, c.g or c[2] or defG or 1, c.b or c[3] or defB or 1, c.a or c[4] or defA or 1
end

local function SetColorInPlace(parentTable, fieldKey, r, g, b, a)
    local col = parentTable[fieldKey]
    if type(col) ~= "table" then
        col = {}
        parentTable[fieldKey] = col
    end
    col.r = r
    col.g = g
    col.b = b
    col.a = a
end

local function SetBarSolidColor(bar, r, g, b, a)
    if not bar then return end
    bar:SetColor(r, g, b, a)
    bar:SetGradientColors(r, g, b, a, r, g, b, a)
end

local function BuildFontString(fontName, size, styleName)
    local fontPath = CFG.fontMapping[fontName] or "$(GAMEPAD_BOLD_FONT)"
    local outline = CFG.styleMapping[styleName] or "outline"
    if outline ~= "" then
        return string_format("%s|%d|%s", fontPath, size, outline)
    end
    return string_format("%s|%d", fontPath, size)
end

local function GetAlertMode()
    local sv = AeternalGroupTools.savedVars
    if not sv or not sv.alert then return "None" end
    return sv.alert.mode or "Text + Beam"
end

local function IsTextAlertEnabled()
    local mode = GetAlertMode()
    return (mode == "Text + Beam" or mode == "Text")
end

local function IsBeamAlertEnabled()
    local mode = GetAlertMode()
    return (mode == "Text + Beam" or mode == "Beam")
end

-- Normalise un ID d'ultime de la même manière que LibGroupCombatStats
local function NormalizeUltId(rawId)
    local id = tonumber(rawId) or 0
    if id <= 0 then return 0 end
    if SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER.GetProgressionDataByAbilityId then
        local progressionData = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(id)
        if progressionData and progressionData.abilityId then
            return progressionData.abilityId
        end
    end
    return id
end

-- Détecte une seule fois au chargement les ultimes de classe à invocation gratuite (ex: Ours du Gardien = 0 / 75)
function UI.BuildZeroCostUltFallbackMap()
    if not GetNumSkillLines or not GetNumSkillAbilities or not IsSkillAbilityUltimate or not GetSpecificSkillAbilityInfo then
        return
    end
    local numLines = GetNumSkillLines(SKILL_TYPE_CLASS)
    for skillLineIndex = 1, numLines do
        local numAbilities = GetNumSkillAbilities(SKILL_TYPE_CLASS, skillLineIndex)
        for skillIndex = 1, numAbilities do
            if IsSkillAbilityUltimate(SKILL_TYPE_CLASS, skillLineIndex, skillIndex) then
                for morph = 0, 2 do
                    local abilityId = GetSpecificSkillAbilityInfo(SKILL_TYPE_CLASS, skillLineIndex, skillIndex, morph, 0)
                    if abilityId and abilityId > 0 then
                        local baseCost = GetAbilityCost(abilityId, MECHANIC_ULTIMATE)
                        if not baseCost or baseCost == 0 then
                            CACHE.zeroCostUltFallbackCost[abilityId] = 75
                            local normId = NormalizeUltId(abilityId)
                            if normId > 0 then
                                CACHE.zeroCostUltFallbackCost[normId] = 75
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Résout le coût réel d'un ultime (gère les ultimes en 2 temps comme l'Ours du Gardien)
local function ResolveEffectiveUltCost(d, isSecondBar)
    local ultId = isSecondBar and d.ult2ID or d.ult1ID
    local cost = isSecondBar and d.ult2Cost or d.ult1Cost
    if cost and cost > 0 then
        return cost
    end
    if not ultId or ultId <= 0 then
        return 0
    end
    if d.isPlayer and not AeternalGroupTools.previewMode then
        local hotbarCat = isSecondBar and HOTBAR_CATEGORY_BACKUP or HOTBAR_CATEGORY_PRIMARY
        local rawSlotId = GetSlotBoundId(ULT_SLOT_INDEX, hotbarCat)
        if rawSlotId and rawSlotId > 0 then
            local liveCost = GetAbilityCost(rawSlotId, MECHANIC_ULTIMATE, nil, "player")
            if liveCost and liveCost > 0 then
                return liveCost
            end
        end
    end
    return CACHE.zeroCostUltFallbackCost[ultId] or 0
end

local function GetCachedUltIcon(abilityId)
    if not abilityId or abilityId <= 0 then return CFG.TEX_BLANK end
    local icon = CACHE.ultIconCache[abilityId]
    if not icon then
        icon = GetAbilityIcon(abilityId)
        if not icon or icon == "" then
            icon = CFG.TEX_BLANK
        end
        CACHE.ultIconCache[abilityId] = icon
    end
    return icon
end

local function TruncateName10(str)
    if type(str) ~= "string" then return "" end
    local trimmed = str:match("^%s*(.-)%s*$") or ""
    if zo_strsub then
        return zo_strsub(trimmed, 1, 10)
    end
    return string_sub(trimmed, 1, 10)
end

local function GetCachedPctStr(pct)
    local clamped = math_max(0, math_min(100, math_floor(pct + 0.5)))
    return CACHE.pctStrCache[clamped] or "0%"
end

local function GetCachedUltNumStr(val)
    local clamped = math_max(0, math_min(500, math_floor(val + 0.5)))
    return CACHE.numStrCache[clamped] or "0"
end

local function GetCachedDistStr(meters)
    local m = math_max(0, math_floor(meters + 0.5))
    if m <= 500 then
        return CACHE.distStrCache[m]
    end
    return string_format("%dm", m)
end

-- Formate "vie_actuelle/vie_max" en format compact (ex: 24k/32k ou 9.5k/32k) avec diffing par slot
local function FormatCompactHpNum(val)
    if val >= 10000 then
        return string_format("%dk", math_floor((val * 0.001) + 0.5))
    elseif val >= 1000 then
        return string_format("%.1fk", math_floor((val * 0.01) + 0.5) * 0.1)
    end
    return tostring(math_floor(val + 0.5))
end

local function GetCompactHealthPair(ui, curHp, maxHp)
    local curKey = (curHp >= 10000) and (20000 + math_floor((curHp * 0.001) + 0.5))
        or ((curHp >= 1000) and (10000 + math_floor((curHp * 0.01) + 0.5)) or math_floor(curHp + 0.5))
    local maxKey = (maxHp >= 10000) and (20000 + math_floor((maxHp * 0.001) + 0.5))
        or ((maxHp >= 1000) and (10000 + math_floor((maxHp * 0.01) + 0.5)) or math_floor(maxHp + 0.5))

    if ui.lastHpPairCurKey ~= curKey or ui.lastHpPairMaxKey ~= maxKey then
        ui.lastHpPairCurKey = curKey
        ui.lastHpPairMaxKey = maxKey
        ui.lastHpPairStr = FormatCompactHpNum(curHp) .. "/" .. FormatCompactHpNum(maxHp)
    end
    return ui.lastHpPairStr
end

-- Double pulsation (identique à TrueRessourceBars)
local function GetDoublePulseAlpha(pulseSpeed)
    local p = math_max(40, pulseSpeed or 120)
    local gap = math_floor(p * 0.7)
    local pause = math_floor(p * 2.4)
    local totalCycle = (4 * p) + gap + pause
    local t = GetFrameTimeMilliseconds() % totalCycle

    if t < p then
        return 1.0 - (0.85 * (t / p))
    elseif t < (2 * p) then
        return 0.15 + (0.85 * ((t - p) / p))
    elseif t < (2 * p + gap) then
        return 1.0
    elseif t < (3 * p + gap) then
        return 1.0 - (0.85 * ((t - (2 * p + gap)) / p))
    elseif t < (4 * p + gap) then
        return 0.15 + (0.85 * ((t - (3 * p + gap)) / p))
    end
    return 1.0
end

local function GetDisplayNameForUnit(unitTag)
    if ZO_ShouldPreferUserId() then
        local dName = GetUnitDisplayName(unitTag)
        if dName and dName ~= "" then return dName end
    end
    return GetUnitName(unitTag) or ""
end

local function IsAllowedByPvPSetting(pvpOnly)
    if not pvpOnly then return true end
    return IsInAvAZone() or IsActiveWorldBattleground()
end

-- ============================================================================
-- APERÇU DE LA PORTÉE DES CAMPS AVANCÉS EN CYRODIIL (Via LibMapPins-1.0)
-- Zéro recréation de pin en mouvement (déplacement par SetLocation + diffing)
-- ============================================================================

function Camp.CanShow()
    if not LibMapPins or not AeternalGroupTools.campPinRegistered then return false end
    local sv = AeternalGroupTools.savedVars
    if not sv or not sv.general.campPreviewEnabled then return false end
    if not IsInCyrodiil() then return false end
    return AeternalGroupTools.forwardCampSlotted
end

function Camp.RemovePin()
    if AeternalGroupTools.campPinPlaced and LibMapPins then
        LibMapPins:RemoveCustomPin(CFG.CAMP_PIN_TYPE, CFG.CAMP_PIN_TYPE)
    end
    AeternalGroupTools.campPinPlaced = false
    AeternalGroupTools.lastCampX = -1
    AeternalGroupTools.lastCampY = -1
end

function Camp.UpdateTick()
    if not Camp.CanShow() then
        if AeternalGroupTools.campLoopActive then
            AeternalGroupTools.campLoopActive = false
            EVENT_MANAGER:UnregisterForUpdate(CFG.CAMP_LOOP_NAME)
        end
        Camp.RemovePin()
        return
    end

    -- Affiche le cercle uniquement lorsque la carte active est la carte de zone Cyrodiil
    if GetMapType() ~= MAPTYPE_ZONE or GetMapFilterType() ~= MAP_FILTER_TYPE_AVA_CYRODIIL then
        if AeternalGroupTools.campPinPlaced then
            Camp.RemovePin()
        end
        return
    end

    local nx, ny = GetMapPlayerPosition("player")
    if not nx or not ny or (nx == 0 and ny == 0) then return end

    local existingPin = LibMapPins:FindCustomPin(CFG.CAMP_PIN_TYPE, CFG.CAMP_PIN_TYPE)
    if existingPin then
        -- Diffing strict : zéro appel API tant que le joueur ne s'est pas déplacé
        if math_abs(nx - AeternalGroupTools.lastCampX) < 0.0001
            and math_abs(ny - AeternalGroupTools.lastCampY) < 0.0001 then
            return
        end
        AeternalGroupTools.lastCampX = nx
        AeternalGroupTools.lastCampY = ny
        AeternalGroupTools.campPinPlaced = true
        if existingPin.SetLocation then
            existingPin:SetLocation(nx, ny, CFG.CAMP_RADIUS)
        else
            LibMapPins:RemoveCustomPin(CFG.CAMP_PIN_TYPE, CFG.CAMP_PIN_TYPE)
            LibMapPins:CreatePin(CFG.CAMP_PIN_TYPE, CFG.CAMP_PIN_TYPE, nx, ny, CFG.CAMP_RADIUS)
        end
    else
        AeternalGroupTools.lastCampX = nx
        AeternalGroupTools.lastCampY = ny
        LibMapPins:CreatePin(CFG.CAMP_PIN_TYPE, CFG.CAMP_PIN_TYPE, nx, ny, CFG.CAMP_RADIUS)
        AeternalGroupTools.campPinPlaced = true
    end
end

function Camp.OnPinAddCallback()
    if Camp.CanShow() and GetMapType() == MAPTYPE_ZONE and GetMapFilterType() == MAP_FILTER_TYPE_AVA_CYRODIIL then
        local nx, ny = GetMapPlayerPosition("player")
        if nx and ny and not (nx == 0 and ny == 0) then
            AeternalGroupTools.lastCampX = nx
            AeternalGroupTools.lastCampY = ny
            LibMapPins:CreatePin(CFG.CAMP_PIN_TYPE, CFG.CAMP_PIN_TYPE, nx, ny, CFG.CAMP_RADIUS)
            AeternalGroupTools.campPinPlaced = true
        end
    end
end

function Camp.NoopResize() end

function Camp.RefreshState(slotId)
    if not LibMapPins or not AeternalGroupTools.campPinRegistered then return end

    local activeSlot = slotId or GetCurrentQuickslot()
    local alliance = AeternalGroupTools.playerAlliance
    if not alliance or alliance == 0 then
        alliance = GetUnitAlliance("player")
        AeternalGroupTools.playerAlliance = alliance
    end

    local expectedTex = CFG.FORWARD_CAMP_TEXTURES[alliance]
    local currentTex = activeSlot and GetSlotTexture(activeSlot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or nil
    AeternalGroupTools.forwardCampSlotted = (expectedTex ~= nil and currentTex == expectedTex)

    if Camp.CanShow() then
        if not AeternalGroupTools.campLoopActive then
            AeternalGroupTools.campLoopActive = true
            EVENT_MANAGER:RegisterForUpdate(CFG.CAMP_LOOP_NAME, AeternalGroupTools.campInterval, Camp.UpdateTick)
        end
        Camp.UpdateTick()
    else
        if AeternalGroupTools.campLoopActive then
            AeternalGroupTools.campLoopActive = false
            EVENT_MANAGER:UnregisterForUpdate(CFG.CAMP_LOOP_NAME)
        end
        Camp.RemovePin()
    end
end

function Camp.OnActiveQuickslotChanged(_, slotId)
    Camp.RefreshState(slotId)
end

function Camp.OnHotbarsUpdated()
    Camp.RefreshState(nil)
end

function Camp.OnWorldMapChanged()
    if AeternalGroupTools.campLoopActive or AeternalGroupTools.campPinPlaced then
        Camp.UpdateTick()
    end
end

function Camp.Setup()
    if not LibMapPins or not LibMapPins.AddPinType then return end
    if AeternalGroupTools.campPinRegistered then return end

    local ok = pcall(function()
        LibMapPins:AddPinType(CFG.CAMP_PIN_TYPE, Camp.OnPinAddCallback, Camp.NoopResize, CFG.CAMP_PIN_DATA, nil)
    end)
    if ok then
        AeternalGroupTools.campPinRegistered = true
        CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", Camp.OnWorldMapChanged)
    end
end

-- ============================================================================
-- NEUTRALISATION SANDBOX-SAFE DU HUD DE GROUPE NATIF (ZO_UnitFramesGroups)
-- ============================================================================

function UI.OnNativeGroupFramesShow(self)
    local sv = AeternalGroupTools.savedVars
    if sv and sv.general.hideBaseUnitFrames and sv.groupFrame.enabled
        and IsAllowedByPvPSetting(sv.general.pvpOnly) then
        self:SetHidden(true)
        self:SetAlpha(0)
        return true
    end
    return false
end

function UI.ApplyBaseUnitFramesSuppression()
    local ctrl = ZO_UnitFramesGroups
    if not ctrl then return end

    local sv = AeternalGroupTools.savedVars
    local shouldHide = sv
        and sv.general.hideBaseUnitFrames
        and sv.groupFrame.enabled
        and IsAllowedByPvPSetting(sv.general.pvpOnly)

    if not CACHE.suppressedControls[ctrl] then
        ZO_PreHookHandler(ctrl, "OnShow", UI.OnNativeGroupFramesShow)
        CACHE.suppressedControls[ctrl] = true
    end

    if shouldHide then
        ctrl:SetHidden(true)
        ctrl:SetAlpha(0)
    else
        ctrl:SetAlpha(1)
        if IsUnitGrouped("player") then
            ctrl:SetHidden(false)
        end
    end
end

-- ============================================================================
-- PRÉ-ALLOCATION DES DONNÉES DES 12 SLOTS (Zéro allocation en combat)
-- ============================================================================

function UI.InitSlotDataPool()
    for i = 1, MAX_GROUP_SLOTS do
        AeternalGroupTools.slotData[i] = {
            slotIndex = i,
            unitTag = CACHE.groupUnitTags[i],
            active = false,
            charName = "",
            displayName = "",
            role = ROLE_NONE,
            classId = 0,
            isLeader = false,
            isPlayer = false,
            isOnline = false,
            isDead = false,
            rezState = 0,           -- 0 = aucun, 1 = en cours de rez, 2 = rez en attente
            inRange = true,
            sameZone = true,
            hp = 0,
            hpMax = 1,
            hpPct = 0,
            shield = 0,
            trauma = 0,
            magPct = 0,
            stamPct = 0,
            hasResourceData = false,
            ultValue = 0,
            ult1ID = 0,
            ult2ID = 0,
            ult1Cost = 0,
            ult2Cost = 0,
            ult1Icon = CFG.TEX_BLANK,
            ult2Icon = CFG.TEX_BLANK,
            hasUltData = false,
            isBackbar = false,
            hasBarSync = false,
            isUltReady = false,
            isCritical = false,
            beamColorKey = 0,       -- 0 = Off, 1 = Dead, 2 = Leader, 3 = Healer, 4 = Tank, 5 = DD
        }
    end
end

function UI.ResetSlotData(d)
    d.active = false
    d.charName = ""
    d.displayName = ""
    d.role = ROLE_NONE
    d.classId = 0
    d.isLeader = false
    d.isPlayer = false
    d.isOnline = false
    d.isDead = false
    d.rezState = 0
    d.inRange = true
    d.sameZone = true
    d.hp = 0
    d.hpMax = 1
    d.hpPct = 0
    d.shield = 0
    d.trauma = 0
    d.magPct = 0
    d.stamPct = 0
    d.hasResourceData = false
    d.ultValue = 0
    d.ult1ID = 0
    d.ult2ID = 0
    d.ult1Cost = 0
    d.ult2Cost = 0
    d.ult1Icon = CFG.TEX_BLANK
    d.ult2Icon = CFG.TEX_BLANK
    d.hasUltData = false
    d.isBackbar = false
    d.hasBarSync = false
    d.isUltReady = false
    d.isCritical = false
    d.beamColorKey = 0
end

-- ============================================================================
-- CRÉATION DES CONTRÔLES UI ET 3D (Pré-alloués au chargement uniquement)
-- ============================================================================

function UI.CreateOuterBlackFrame(wm, prefix, parent)
    local holder = wm:CreateControl(prefix .. "OuterHolder", parent, CT_CONTROL)
    holder:SetAnchorFill()
    holder:SetDrawTier(DT_LOW)

    local top = wm:CreateControl(prefix .. "OuterTop", holder, CT_TEXTURE)
    top:SetAnchor(TOPLEFT, parent, TOPLEFT, -BORDER_SIZE, -BORDER_SIZE)
    top:SetAnchor(BOTTOMRIGHT, parent, TOPRIGHT, BORDER_SIZE, 0)
    top:SetColor(0, 0, 0, 1)
    top:SetDrawTier(DT_LOW)

    local bottom = wm:CreateControl(prefix .. "OuterBottom", holder, CT_TEXTURE)
    bottom:SetAnchor(TOPLEFT, parent, BOTTOMLEFT, -BORDER_SIZE, 0)
    bottom:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, BORDER_SIZE, BORDER_SIZE)
    bottom:SetColor(0, 0, 0, 1)
    bottom:SetDrawTier(DT_LOW)

    local left = wm:CreateControl(prefix .. "OuterLeft", holder, CT_TEXTURE)
    left:SetAnchor(TOPLEFT, parent, TOPLEFT, -BORDER_SIZE, 0)
    left:SetAnchor(BOTTOMRIGHT, parent, BOTTOMLEFT, 0, 0)
    left:SetColor(0, 0, 0, 1)
    left:SetDrawTier(DT_LOW)

    local right = wm:CreateControl(prefix .. "OuterRight", holder, CT_TEXTURE)
    right:SetAnchor(TOPLEFT, parent, TOPRIGHT, 0, 0)
    right:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, BORDER_SIZE, 0)
    right:SetColor(0, 0, 0, 1)
    right:SetDrawTier(DT_LOW)

    return holder
end

function UI.CreateHighlightBorder(wm, prefix, parent, thickness, drawTier, drawLayer, drawLevel)
    local holder = wm:CreateControl(prefix .. "Holder", parent, CT_CONTROL)
    holder:SetAnchorFill()
    holder:SetDrawTier(drawTier)
    holder:SetDrawLayer(drawLayer)
    holder:SetDrawLevel(drawLevel or 1)
    holder:SetHidden(true)

    local t = wm:CreateControl(prefix .. "T", holder, CT_TEXTURE)
    t:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, 0)
    t:SetAnchor(BOTTOMRIGHT, holder, TOPRIGHT, 0, thickness)
    t:SetDrawLayer(drawLayer)
    t:SetDrawTier(drawTier)
    t:SetDrawLevel(drawLevel or 1)

    local b = wm:CreateControl(prefix .. "B", holder, CT_TEXTURE)
    b:SetAnchor(TOPLEFT, holder, BOTTOMLEFT, 0, -thickness)
    b:SetAnchor(BOTTOMRIGHT, holder, BOTTOMRIGHT, 0, 0)
    b:SetDrawLayer(drawLayer)
    b:SetDrawTier(drawTier)
    b:SetDrawLevel(drawLevel or 1)

    local l = wm:CreateControl(prefix .. "L", holder, CT_TEXTURE)
    l:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, thickness)
    l:SetAnchor(BOTTOMRIGHT, holder, BOTTOMLEFT, thickness, -thickness)
    l:SetDrawLayer(drawLayer)
    l:SetDrawTier(drawTier)
    l:SetDrawLevel(drawLevel or 1)

    local r = wm:CreateControl(prefix .. "R", holder, CT_TEXTURE)
    r:SetAnchor(TOPLEFT, holder, TOPRIGHT, -thickness, thickness)
    r:SetAnchor(BOTTOMRIGHT, holder, BOTTOMRIGHT, 0, -thickness)
    r:SetDrawLayer(drawLayer)
    r:SetDrawTier(drawTier)
    r:SetDrawLevel(drawLevel or 1)

    return { holder = holder, t = t, b = b, l = l, r = r }
end

function UI.SetHighlightBorderColor(borderObj, r, g, b, a)
    borderObj.t:SetColor(r, g, b, a)
    borderObj.b:SetColor(r, g, b, a)
    borderObj.l:SetColor(r, g, b, a)
    borderObj.r:SetColor(r, g, b, a)
end

function UI.CreateGroupSlotControl(index)
    local wm = WINDOW_MANAGER
    local prefix = ADDON_NAME .. "_Slot" .. index

    local container = wm:CreateControl(prefix .. "Container", AeternalGroupTools.groupFrameRoot, CT_CONTROL)
    container:SetHidden(true)

    UI.CreateOuterBlackFrame(wm, prefix, container)

    local bg = wm:CreateControl(prefix .. "BG", container, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetDrawTier(DT_LOW)
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetDrawLevel(0)

    local leaderBorder = UI.CreateHighlightBorder(wm, prefix .. "LeadBdr", container, 2, DT_HIGH, DL_OVERLAY, 12)
    local alertBorder = UI.CreateHighlightBorder(wm, prefix .. "AlertBdr", container, 4, DT_HIGH, DL_OVERLAY, 15)

    local barsArea = wm:CreateControl(prefix .. "BarsArea", container, CT_CONTROL)
    barsArea:SetDrawTier(DT_MEDIUM)

    local healthBG = wm:CreateControl(prefix .. "HealthBG", barsArea, CT_TEXTURE)
    healthBG:SetColor(0.08, 0.08, 0.10, 0.9)
    healthBG:SetDrawTier(DT_LOW)
    healthBG:SetDrawLayer(DL_BACKGROUND)
    healthBG:SetDrawLevel(1)

    local healthBar = wm:CreateControl(prefix .. "HealthBar", barsArea, CT_STATUSBAR)
    healthBar:SetBarAlignment(BAR_ALIGNMENT_NORMAL)
    healthBar:SetDrawTier(DT_MEDIUM)
    healthBar:SetDrawLayer(DL_CONTROLS)
    healthBar:SetDrawLevel(2)

    local shieldBar = wm:CreateControl(prefix .. "ShieldBar", healthBar, CT_STATUSBAR)
    shieldBar:SetBarAlignment(BAR_ALIGNMENT_NORMAL)
    shieldBar:SetDrawTier(DT_MEDIUM)
    shieldBar:SetDrawLayer(DL_CONTROLS)
    shieldBar:SetDrawLevel(5)
    shieldBar:SetMinMax(0, 1)
    shieldBar:SetValue(1)
    shieldBar:SetHidden(true)

    local traumaBar = wm:CreateControl(prefix .. "TraumaBar", healthBar, CT_STATUSBAR)
    traumaBar:SetBarAlignment(BAR_ALIGNMENT_REVERSE)
    traumaBar:SetDrawTier(DT_MEDIUM)
    traumaBar:SetDrawLayer(DL_CONTROLS)
    traumaBar:SetDrawLevel(6)
    traumaBar:SetMinMax(0, 1)
    traumaBar:SetValue(1)
    traumaBar:SetHidden(true)

    local alertFlash = wm:CreateControl(prefix .. "AlertFlash", healthBar, CT_TEXTURE)
    alertFlash:SetAnchorFill()
    alertFlash:SetDrawTier(DT_MEDIUM)
    alertFlash:SetDrawLayer(DL_CONTROLS)
    alertFlash:SetDrawLevel(8)
    alertFlash:SetHidden(true)

    local magBG = wm:CreateControl(prefix .. "MagBG", barsArea, CT_TEXTURE)
    magBG:SetColor(0.06, 0.06, 0.08, 0.9)
    magBG:SetDrawTier(DT_LOW)
    magBG:SetDrawLayer(DL_BACKGROUND)
    magBG:SetDrawLevel(1)

    local magBar = wm:CreateControl(prefix .. "MagBar", barsArea, CT_STATUSBAR)
    magBar:SetBarAlignment(BAR_ALIGNMENT_NORMAL)
    magBar:SetMinMax(0, 1)
    magBar:SetValue(0)
    magBar:SetDrawTier(DT_MEDIUM)
    magBar:SetDrawLayer(DL_CONTROLS)
    magBar:SetDrawLevel(2)

    local stamBG = wm:CreateControl(prefix .. "StamBG", barsArea, CT_TEXTURE)
    stamBG:SetColor(0.06, 0.06, 0.08, 0.9)
    stamBG:SetDrawTier(DT_LOW)
    stamBG:SetDrawLayer(DL_BACKGROUND)
    stamBG:SetDrawLevel(1)

    local stamBar = wm:CreateControl(prefix .. "StamBar", barsArea, CT_STATUSBAR)
    stamBar:SetBarAlignment(BAR_ALIGNMENT_NORMAL)
    stamBar:SetMinMax(0, 1)
    stamBar:SetValue(0)
    stamBar:SetDrawTier(DT_MEDIUM)
    stamBar:SetDrawLayer(DL_CONTROLS)
    stamBar:SetDrawLevel(2)

    local classIcon = wm:CreateControl(prefix .. "Class", healthBar, CT_TEXTURE)
    classIcon:SetDrawTier(DT_HIGH)
    classIcon:SetDrawLayer(DL_OVERLAY)
    classIcon:SetDrawLevel(10)

    local roleIcon = wm:CreateControl(prefix .. "Role", healthBar, CT_TEXTURE)
    roleIcon:SetDrawTier(DT_HIGH)
    roleIcon:SetDrawLayer(DL_OVERLAY)
    roleIcon:SetDrawLevel(10)

    local crownIcon = wm:CreateControl(prefix .. "Crown", healthBar, CT_TEXTURE)
    crownIcon:SetTexture(CFG.TEX_LEADER)
    crownIcon:SetDrawTier(DT_HIGH)
    crownIcon:SetDrawLayer(DL_OVERLAY)
    crownIcon:SetDrawLevel(10)
    crownIcon:SetHidden(true)

    local nameLabel = wm:CreateControl(prefix .. "Name", healthBar, CT_LABEL)
    nameLabel:SetDrawTier(DT_HIGH)
    nameLabel:SetDrawLayer(DL_OVERLAY)
    nameLabel:SetDrawLevel(10)
    nameLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameLabel:SetMaxLineCount(1)

    local infoUnderLabel = wm:CreateControl(prefix .. "InfoUnder", healthBar, CT_LABEL)
    infoUnderLabel:SetDrawTier(DT_HIGH)
    infoUnderLabel:SetDrawLayer(DL_OVERLAY)
    infoUnderLabel:SetDrawLevel(10)
    infoUnderLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    infoUnderLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    infoUnderLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    infoUnderLabel:SetMaxLineCount(1)

    local infoRightLabel = wm:CreateControl(prefix .. "InfoRight", healthBar, CT_LABEL)
    infoRightLabel:SetDrawTier(DT_HIGH)
    infoRightLabel:SetDrawLayer(DL_OVERLAY)
    infoRightLabel:SetDrawLevel(10)
    infoRightLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    infoRightLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    infoRightLabel:SetMaxLineCount(1)

    local ult1Box = wm:CreateControl(prefix .. "Ult1Box", container, CT_CONTROL)
    local ult1BG = wm:CreateControl(prefix .. "Ult1BG", ult1Box, CT_TEXTURE)
    ult1BG:SetAnchorFill()
    ult1BG:SetColor(0.03, 0.03, 0.04, 0.95)
    ult1BG:SetDrawTier(DT_LOW)

    local ult1Icon = wm:CreateControl(prefix .. "Ult1Icon", ult1Box, CT_TEXTURE)
    ult1Icon:SetAnchorFill()
    ult1Icon:SetDrawTier(DT_MEDIUM)
    ult1Icon:SetDrawLevel(2)

    local ult1Shade = wm:CreateControl(prefix .. "Ult1Shade", ult1Box, CT_TEXTURE)
    ult1Shade:SetAnchor(TOPLEFT, ult1Box, TOPLEFT, 0, 0)
    ult1Shade:SetAnchor(TOPRIGHT, ult1Box, TOPRIGHT, 0, 0)
    ult1Shade:SetColor(0, 0, 0, 0.68)
    ult1Shade:SetDrawTier(DT_MEDIUM)
    ult1Shade:SetDrawLevel(5)

    local ult2Box = wm:CreateControl(prefix .. "Ult2Box", container, CT_CONTROL)
    local ult2BG = wm:CreateControl(prefix .. "Ult2BG", ult2Box, CT_TEXTURE)
    ult2BG:SetAnchorFill()
    ult2BG:SetColor(0.03, 0.03, 0.04, 0.95)
    ult2BG:SetDrawTier(DT_LOW)

    local ult2Icon = wm:CreateControl(prefix .. "Ult2Icon", ult2Box, CT_TEXTURE)
    ult2Icon:SetAnchorFill()
    ult2Icon:SetDrawTier(DT_MEDIUM)
    ult2Icon:SetDrawLevel(2)

    local ult2Shade = wm:CreateControl(prefix .. "Ult2Shade", ult2Box, CT_TEXTURE)
    ult2Shade:SetAnchor(TOPLEFT, ult2Box, TOPLEFT, 0, 0)
    ult2Shade:SetAnchor(TOPRIGHT, ult2Box, TOPRIGHT, 0, 0)
    ult2Shade:SetColor(0, 0, 0, 0.68)
    ult2Shade:SetDrawTier(DT_MEDIUM)
    ult2Shade:SetDrawLevel(5)

    return {
        container = container,
        bg = bg,
        leaderBorder = leaderBorder,
        alertBorder = alertBorder,
        alertFlash = alertFlash,
        barsArea = barsArea,
        healthBG = healthBG,
        healthBar = healthBar,
        shieldBar = shieldBar,
        traumaBar = traumaBar,
        magBG = magBG,
        magBar = magBar,
        stamBG = stamBG,
        stamBar = stamBar,
        classIcon = classIcon,
        roleIcon = roleIcon,
        crownIcon = crownIcon,
        nameLabel = nameLabel,
        infoUnderLabel = infoUnderLabel,
        infoRightLabel = infoRightLabel,
        ult1Box = ult1Box,
        ult1Icon = ult1Icon,
        ult1Shade = ult1Shade,
        ult2Box = ult2Box,
        ult2Icon = ult2Icon,
        ult2Shade = ult2Shade,
        healthWidth = 100,
        healthHeight = 20,
        nameHeight = 16,
        underHeight = 14,
        smallIconSize = 13,
        ultBoxSize = 24,
        lastVisualPos = -1,
        lastHp = -1,
        lastHpMax = -1,
        lastHpPairCurKey = -1,
        lastHpPairMaxKey = -1,
        lastHpPairStr = "",
        lastShieldW = -1,
        lastTraumaW = -1,
        lastMag = -1,
        lastStam = -1,
        lastUltReady = nil,
        lastName = nil,
        lastNameColorKey = -1,
        lastInfoUnder = nil,
        lastInfoRight = nil,
        lastInfoUnderColorKey = -1,
        lastInfoRightColorKey = -1,
        lastClassTex = nil,
        lastRoleTex = nil,
        lastUlt1Tex = nil,
        lastUlt2Tex = nil,
        lastUlt1ShadeH = -1,
        lastUlt2ShadeH = -1,
        lastAlpha = -1,
        lastIconLayoutState = -1,
    }
end

function UI.CreateUltSummaryControl()
    local wm = WINDOW_MANAGER
    local prefix = ADDON_NAME .. "_UltSummary"

    local container = wm:CreateControl(prefix .. "Container", AeternalGroupTools.root, CT_CONTROL)
    container:SetHidden(true)

    UI.CreateOuterBlackFrame(wm, prefix, container)

    local bg = wm:CreateControl(prefix .. "BG", container, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetDrawTier(DT_LOW)

    local borderBarA = wm:CreateControl(prefix .. "BorderA", container, CT_TEXTURE)
    borderBarA:SetDrawTier(DT_MEDIUM)

    local borderBarB = wm:CreateControl(prefix .. "BorderB", container, CT_TEXTURE)
    borderBarB:SetDrawTier(DT_MEDIUM)

    local label = wm:CreateControl(prefix .. "Label", container, CT_LABEL)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawTier(DT_HIGH)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)

    return {
        container = container,
        bg = bg,
        borderBarA = borderBarA,
        borderBarB = borderBarB,
        label = label,
        padL = 8,
        padR = 8,
        lastTotalCount = -1,
        lastTotalReady = -1,
        lastDdCount = -1,
        lastDdReady = -1,
        lastHealCount = -1,
        lastHealReady = -1,
        lastTankCount = -1,
        lastTankReady = -1,
        lastFlagsKey = -1,
        lastPushReady = nil,
        lastWidth = -1,
    }
end

function UI.CreateCustomTrackersControl()
    local wm = WINDOW_MANAGER
    local rootPrefix = ADDON_NAME .. "_CustomTrackers"

    local container = wm:CreateControl(rootPrefix .. "Container", AeternalGroupTools.root, CT_CONTROL)
    container:SetHidden(true)

    for i = 1, MAX_CUSTOM_TRACKERS do
        local prefix = rootPrefix .. "_" .. i
        local box = wm:CreateControl(prefix .. "Box", container, CT_CONTROL)
        box:SetHidden(true)

        UI.CreateOuterBlackFrame(wm, prefix, box)

        local bg = wm:CreateControl(prefix .. "BG", box, CT_TEXTURE)
        bg:SetAnchorFill()
        bg:SetDrawTier(DT_LOW)

        local borderBarA = wm:CreateControl(prefix .. "BorderA", box, CT_TEXTURE)
        borderBarA:SetDrawTier(DT_MEDIUM)

        local borderBarB = wm:CreateControl(prefix .. "BorderB", box, CT_TEXTURE)
        borderBarB:SetDrawTier(DT_MEDIUM)

        local icon = wm:CreateControl(prefix .. "Icon", box, CT_TEXTURE)
        icon:SetDrawTier(DT_HIGH)

        local label = wm:CreateControl(prefix .. "Label", box, CT_LABEL)
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawTier(DT_HIGH)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetMaxLineCount(1)

        AeternalGroupTools.customTrackersUI[i] = {
            box = box,
            bg = bg,
            borderBarA = borderBarA,
            borderBarB = borderBarB,
            icon = icon,
            label = label,
            rawId = 0,
            normId = 0,
            shortName = STR.ULT_FALLBACK .. i,
            iconPath = CFG.TEX_BLANK,
            lastMatchedReady = -1,
            lastMatchedTotal = -1,
            lastIcon = nil,
            lastReadyState = nil,
        }
    end

    return { container = container }
end

function UI.CreateScreenAlertsControls()
    local wm = WINDOW_MANAGER
    local rootPrefix = ADDON_NAME .. "_ScreenAlert"

    local container = wm:CreateControl(rootPrefix .. "Container", AeternalGroupTools.root, CT_CONTROL)
    container:SetDimensions(300, 160)
    container:SetHidden(true)
    AeternalGroupTools.screenAlertsRoot = container

    for i = 1, MAX_SCREEN_ALERTS do
        local prefix = rootPrefix .. "_" .. i
        local box = wm:CreateControl(prefix .. "Box", container, CT_CONTROL)
        box:SetHidden(true)

        local outerHolder = UI.CreateOuterBlackFrame(wm, prefix, box)

        local bg = wm:CreateControl(prefix .. "BG", box, CT_TEXTURE)
        bg:SetAnchorFill()
        bg:SetDrawTier(DT_LOW)

        local borderBarA = wm:CreateControl(prefix .. "BorderA", box, CT_TEXTURE)
        borderBarA:SetDrawTier(DT_MEDIUM)

        local borderBarB = wm:CreateControl(prefix .. "BorderB", box, CT_TEXTURE)
        borderBarB:SetDrawTier(DT_MEDIUM)

        local label = wm:CreateControl(prefix .. "Label", box, CT_LABEL)
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawTier(DT_HIGH)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetMaxLineCount(1)

        AeternalGroupTools.screenAlertsUI[i] = {
            box = box,
            outerHolder = outerHolder,
            bg = bg,
            borderBarA = borderBarA,
            borderBarB = borderBarB,
            label = label,
            padL = 10,
            padR = 10,
            lastText = nil,
            lastWidth = -1,
            lastRowIndex = -1,
        }
    end
end

function UI.CreateCombatIndicatorControl()
    local wm = WINDOW_MANAGER
    local prefix = ADDON_NAME .. "_CombatInd"

    local container = wm:CreateControl(prefix .. "Container", AeternalGroupTools.combatRoot, CT_CONTROL)
    container:SetHidden(true)

    local outerHolder = UI.CreateOuterBlackFrame(wm, prefix, container)

    local bg = wm:CreateControl(prefix .. "BG", container, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetDrawTier(DT_LOW)

    local borderBarA = wm:CreateControl(prefix .. "BorderA", container, CT_TEXTURE)
    borderBarA:SetDrawTier(DT_MEDIUM)

    local borderBarB = wm:CreateControl(prefix .. "BorderB", container, CT_TEXTURE)
    borderBarB:SetDrawTier(DT_MEDIUM)

    local label = wm:CreateControl(prefix .. "Label", container, CT_LABEL)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawTier(DT_HIGH)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)

    return {
        container = container,
        outerHolder = outerHolder,
        bg = bg,
        borderBarA = borderBarA,
        borderBarB = borderBarB,
        label = label,
        padL = 8,
        padR = 8,
        lastState = nil,
        lastWidth = -1,
    }
end

function UI.CreateSingleBeam3D(wm, name, top)
    local tex = wm:CreateControl(name, top, CT_TEXTURE)
    tex:Create3DRenderSpace()
    tex:SetDrawLevel(1)
    tex:SetTexture(CFG.TEX_BEAM)
    tex:Set3DRenderSpaceOrigin(0, 0, 0)
    tex:SetHidden(true)
    return {
        tex = tex,
        lastColorKey = -1,
    }
end

function UI.CreateAll3DControls()
    local wm = WINDOW_MANAGER
    local top = wm:CreateTopLevelWindow(ADDON_NAME .. "3DRoot")
    top:SetDrawLayer(0)
    top:SetMouseEnabled(false)
    top:SetMovable(false)

    -- 1. Flèche au-dessus de la tête du Leader
    local tex = wm:CreateControl(ADDON_NAME .. "LeaderMarkerTex", top, CT_TEXTURE)
    tex:Create3DRenderSpace()
    tex:SetDrawLevel(1)
    tex:Set3DRenderSpaceOrigin(0, 0, 0)
    tex:SetHidden(true)

    AeternalGroupTools.marker3D = {
        toplevel = top,
        tex = tex,
        baseOffsetY = 3.8,
        baseSize = 2.6,
        lastTexture = nil,
    }

    -- 2. Flèche au sol autour du joueur + distance en mètres sous les pieds (SPACE_WORLD)
    local groundRoot = wm:CreateControl(ADDON_NAME .. "GroundArrowRoot", top, CT_CONTROL)
    if groundRoot.SetSpace and SPACE_WORLD then
        groundRoot:SetSpace(SPACE_WORLD)
    end
    groundRoot:SetDimensions(100, 100)
    groundRoot:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    groundRoot:SetTransformNormalizedOriginPoint(0.5, 0.5)
    groundRoot:SetScale(1 / 100)
    groundRoot:SetTransformRotation(-math_pi * 0.5, 0, 0)
    groundRoot:SetHidden(true)

    local arrowDiv = wm:CreateControl(ADDON_NAME .. "GroundArrowDiv", groundRoot, CT_CONTROL)
    arrowDiv:SetAnchor(CENTER, groundRoot, CENTER, 0, 0)
    arrowDiv:SetTransformOffset(0, -1.2, 0)

    local arrowTex = wm:CreateControl(ADDON_NAME .. "GroundArrowTex", arrowDiv, CT_TEXTURE)
    arrowTex:SetAnchor(CENTER, arrowDiv, CENTER, 0, 0)
    arrowTex:SetDimensions(100, 100)
    arrowTex:SetTransformOffset(0, 0, -0.25)
    arrowTex:SetTextureCoords(0, 1, 1, 0)

    local textDiv = wm:CreateControl(ADDON_NAME .. "GroundTextDiv", groundRoot, CT_CONTROL)
    textDiv:SetAnchor(CENTER, groundRoot, CENTER, 0, 0)
    textDiv:SetTransformRotation(math_pi * 0.5, 0, 0)

    local distLabel = wm:CreateControl(ADDON_NAME .. "GroundDistLabel", textDiv, CT_LABEL)
    distLabel:SetAnchor(CENTER, textDiv, CENTER, 0, 20)
    distLabel:SetDimensions(200, 100)
    distLabel:SetFont("$(GAMEPAD_BOLD_FONT)|22|thick-outline")
    distLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    distLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    distLabel:SetScale(1.25)

    AeternalGroupTools.ground3D = {
        root = groundRoot,
        arrowDiv = arrowDiv,
        arrowTex = arrowTex,
        textDiv = textDiv,
        distLabel = distLabel,
        verticalOffsetCm = 50,
        lastTexture = nil,
        lastDistMeters = -1,
        lastDistColorKey = -1,
    }

    -- 3. Pré-allocation des 12 rayons lumineux (1 par slot groupe) + 1 rayon dédié au test solo
    for i = 1, MAX_GROUP_SLOTS do
        AeternalGroupTools.beams3D[i] = UI.CreateSingleBeam3D(wm, ADDON_NAME .. "Beam3D_" .. i, top)
    end
    AeternalGroupTools.testBeam3D = UI.CreateSingleBeam3D(wm, ADDON_NAME .. "TestBeam3D", top)
end

-- ============================================================================
-- STYLISATION DES FENÊTRES ET DES RAYONS 3D
-- ============================================================================

function UI.ApplySideBorders(container, barA, barB, borderPos, r, g, b, a)
    barA:SetColor(r, g, b, a)
    barB:SetColor(r, g, b, a)
    barA:ClearAnchors()
    barB:ClearAnchors()

    local padL, padR, padT, padB = 6, 6, 2, 2

    if borderPos == "Hidden" then
        SetHiddenIfChanged(barA, true)
        SetHiddenIfChanged(barB, true)
    elseif borderPos == "Left" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetWidth(3)
        padL = 8
    elseif borderPos == "Right" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barA:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barA:SetWidth(3)
        padR = 8
    elseif borderPos == "Left & Right" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, false)
        barA:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetWidth(3)
        barB:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barB:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barB:SetWidth(3)
        padL = 8
        padR = 8
    elseif borderPos == "Bottom" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barA:SetHeight(3)
        padB = 4
    elseif borderPos == "Top" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barA:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barA:SetHeight(3)
        padT = 4
    elseif borderPos == "Bottom & Top" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, false)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barA:SetHeight(3)
        barB:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barB:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barB:SetHeight(3)
        padB = 4
        padT = 4
    end

    return padL, padR, padT, padB
end

function UI.RebuildCustomTrackersMetadata()
    local cfg = AeternalGroupTools.savedVars.customTrackers
    if not cfg then return end

    for i = 1, MAX_CUSTOM_TRACKERS do
        local entry = cfg.entries[i]
        local ui = AeternalGroupTools.customTrackersUI[i]
        if entry and ui then
            local rawId = tonumber(entry.abilityId) or 0
            ui.rawId = rawId
            ui.normId = NormalizeUltId(rawId)
            local shortName = TruncateName10(entry.name)
            ui.shortName = (shortName ~= "") and shortName or (STR.ULT_FALLBACK .. i)
            ui.iconPath = GetCachedUltIcon(rawId)
            ui.lastMatchedReady = -1
            ui.lastMatchedTotal = -1
            ui.lastReadyState = nil
        end
    end
end

UpdateSlotPositions = function(force)
    local cfg = AeternalGroupTools.savedVars.groupFrame
    local root = AeternalGroupTools.groupFrameRoot
    local cardW = cfg.cardWidth
    local cardH = cfg.cardHeight
    local colGap = cfg.colSpacing
    local rowGap = cfg.rowSpacing
    local isVertical = (cfg.layout == "1 Column (1x12)")
    local block1H = (cardH * SLOTS_PER_COLUMN) + (rowGap * (SLOTS_PER_COLUMN - 1))

    local count = 0
    if cfg.sortByRole then
        for pass = 1, 5 do
            for i = 1, MAX_GROUP_SLOTS do
                local d = AeternalGroupTools.slotData[i]
                if d.active then
                    local match = false
                    if pass == 1 then
                        match = d.isLeader
                    elseif pass == 2 then
                        match = (not d.isLeader) and (d.role == ROLE_HEAL)
                    elseif pass == 3 then
                        match = (not d.isLeader) and (d.role == ROLE_TANK)
                    elseif pass == 4 then
                        match = (not d.isLeader) and (d.role == ROLE_DPS)
                    else
                        match = (not d.isLeader) and (d.role ~= ROLE_HEAL and d.role ~= ROLE_TANK and d.role ~= ROLE_DPS)
                    end
                    if match then
                        count = count + 1
                        CACHE.reusableSortOrder[count] = i
                    end
                end
            end
        end
    else
        for i = 1, MAX_GROUP_SLOTS do
            if AeternalGroupTools.slotData[i].active then
                count = count + 1
                CACHE.reusableSortOrder[count] = i
            end
        end
    end

    for visualIdx = 1, count do
        local slotIdx = CACHE.reusableSortOrder[visualIdx]
        local ui = AeternalGroupTools.slotsUI[slotIdx]
        if force or ui.lastVisualPos ~= visualIdx then
            ui.lastVisualPos = visualIdx
            local isSecondGroup = (visualIdx > SLOTS_PER_COLUMN)
            local rowIdx = (visualIdx - 1) % SLOTS_PER_COLUMN
            local offX, offY
            if isVertical then
                offX = 0
                offY = isSecondGroup
                    and (block1H + colGap + (rowIdx * (cardH + rowGap)))
                    or (rowIdx * (cardH + rowGap))
            else
                offX = isSecondGroup and (cardW + colGap) or 0
                offY = rowIdx * (cardH + rowGap)
            end
            ui.container:ClearAnchors()
            ui.container:SetAnchor(TOPLEFT, root, TOPLEFT, offX, offY)
        end
    end
end

function UI.ApplyGroupFrameVisuals()
    local cfg = AeternalGroupTools.savedVars.groupFrame
    local col = AeternalGroupTools.savedVars.colors
    local alertCfg = AeternalGroupTools.savedVars.alert

    local cardW = cfg.cardWidth
    local cardH = cfg.cardHeight
    local colGap = cfg.colSpacing
    local rowGap = cfg.rowSpacing
    local isVertical = (cfg.layout == "1 Column (1x12)")
    local block1H = (cardH * SLOTS_PER_COLUMN) + (rowGap * (SLOTS_PER_COLUMN - 1))

    local totalW = isVertical and cardW or ((cardW * 2) + colGap)
    local totalH = isVertical and ((block1H * 2) + colGap) or block1H

    local root = AeternalGroupTools.groupFrameRoot
    root:ClearAnchors()
    root:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)
    root:SetDimensions(totalW, totalH)

    local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.9
    local sr, sg, sb, sa = GetRGBA(col.shield, 0.75, 0.25, 0.95, 0.75)
    local tr, tg, tb, ta = GetRGBA(col.trauma, 0.65, 0.78, 0.88, 0.80)
    local mr, mg, mb, ma = GetRGBA(col.magicka, 0.15, 0.45, 0.95, 1)
    local stR, stG, stB, stA = GetRGBA(col.stamina, 0.15, 0.85, 0.25, 1)
    local lr, lg, lb, la = GetRGBA(col.leaderBorder, 1.0, 0.82, 0.15, 1)
    local ar, ag, ab, aa = GetRGBA(alertCfg.color, 1.0, 0.2, 0.2, 1)

    local pad = 2
    local innerH = math_max(20, cardH - (pad * 2))
    local ultSize = math_max(20, math_min(innerH, math_floor(cardW * 0.17)))
    local ultGap = 2
    local ultBlockW = (ultSize * 2) + ultGap + 2
    local barsW = math_max(60, cardW - (pad * 2) - ultBlockW)

    local resH = cfg.showMagStam and math_max(4, cfg.resourceHeight or 6) or 0
    local resBlockH = cfg.showMagStam and ((resH * 2) + 2) or 0
    local healthH = math_max(14, innerH - resBlockH)
    local smallIconSz = math_max(11, math_min(14, math_floor((healthH - 2) * 0.5)))

    local underMode = cfg.infoUnderMode or "Health Percent"
    local rightMode = cfg.infoRightMode or "Ult Percent"
    local hasUnder = (underMode ~= "Hidden")
    local hasRight = (rightMode ~= "Hidden")

    local nameH = hasUnder and math_floor(healthH * 0.54) or healthH
    local underH = hasUnder and (healthH - nameH) or 0

    local effNameSize = math_min(cfg.fontSize or 15, math_max(10, nameH - 1))
    local effUnderSize = hasUnder and math_min(cfg.underFontSize or 14, math_max(10, underH - 1)) or 12
    local effRightSize = math_min(cfg.rightFontSize or 17, math_max(10, healthH - 2))

    local mainFont = BuildFontString(cfg.font, effNameSize, cfg.fontStyle)
    local underFont = BuildFontString(cfg.font, effUnderSize, cfg.fontStyle)
    local rightFont = BuildFontString(cfg.font, effRightSize, cfg.fontStyle)

    for i = 1, MAX_GROUP_SLOTS do
        local ui = AeternalGroupTools.slotsUI[i]
        ui.container:SetDimensions(cardW, cardH)

        ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
        SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

        UI.SetHighlightBorderColor(ui.leaderBorder, lr, lg, lb, la)
        UI.SetHighlightBorderColor(ui.alertBorder, ar, ag, ab, aa)
        ui.alertFlash:SetColor(ar, ag, ab, 0.40)

        ui.barsArea:ClearAnchors()
        ui.barsArea:SetAnchor(TOPLEFT, ui.container, TOPLEFT, pad, pad)
        ui.barsArea:SetDimensions(barsW, innerH)

        ui.healthBG:ClearAnchors()
        ui.healthBG:SetAnchor(TOPLEFT, ui.barsArea, TOPLEFT, 0, 0)
        ui.healthBG:SetDimensions(barsW, healthH)

        ui.healthBar:ClearAnchors()
        ui.healthBar:SetAnchor(TOPLEFT, ui.barsArea, TOPLEFT, 0, 0)
        ui.healthBar:SetDimensions(barsW, healthH)

        ui.shieldBar:ClearAnchors()
        ui.shieldBar:SetAnchor(LEFT, ui.healthBar, LEFT, 0, 0)
        ui.shieldBar:SetHeight(healthH)
        SetBarSolidColor(ui.shieldBar, sr, sg, sb, sa)

        ui.traumaBar:ClearAnchors()
        ui.traumaBar:SetAnchor(RIGHT, ui.healthBar, RIGHT, 0, 0)
        ui.traumaBar:SetHeight(healthH)
        SetBarSolidColor(ui.traumaBar, tr, tg, tb, ta)

        SetHiddenIfChanged(ui.magBG, not cfg.showMagStam)
        SetHiddenIfChanged(ui.magBar, not cfg.showMagStam)
        SetHiddenIfChanged(ui.stamBG, not cfg.showMagStam)
        SetHiddenIfChanged(ui.stamBar, not cfg.showMagStam)

        if cfg.showMagStam then
            local magY = healthH + 1
            local stamY = magY + resH + 1

            ui.magBG:ClearAnchors()
            ui.magBG:SetAnchor(TOPLEFT, ui.barsArea, TOPLEFT, 0, magY)
            ui.magBG:SetDimensions(barsW, resH)

            ui.magBar:ClearAnchors()
            ui.magBar:SetAnchor(TOPLEFT, ui.barsArea, TOPLEFT, 0, magY)
            ui.magBar:SetDimensions(barsW, resH)
            SetBarSolidColor(ui.magBar, mr, mg, mb, ma)

            ui.stamBG:ClearAnchors()
            ui.stamBG:SetAnchor(TOPLEFT, ui.barsArea, TOPLEFT, 0, stamY)
            ui.stamBG:SetDimensions(barsW, resH)

            ui.stamBar:ClearAnchors()
            ui.stamBar:SetAnchor(TOPLEFT, ui.barsArea, TOPLEFT, 0, stamY)
            ui.stamBar:SetDimensions(barsW, resH)
            SetBarSolidColor(ui.stamBar, stR, stG, stB, stA)
        end

        ui.classIcon:ClearAnchors()
        ui.classIcon:SetAnchor(TOPLEFT, ui.healthBar, TOPLEFT, 1, 1)
        ui.classIcon:SetDimensions(smallIconSz, smallIconSz)

        ui.roleIcon:ClearAnchors()
        ui.roleIcon:SetAnchor(BOTTOMLEFT, ui.healthBar, BOTTOMLEFT, 1, -1)
        ui.roleIcon:SetDimensions(smallIconSz, smallIconSz)

        ui.crownIcon:SetDimensions(smallIconSz, smallIconSz)

        ui.infoRightLabel:SetFont(rightFont)
        ui.infoRightLabel:ClearAnchors()
        ui.infoRightLabel:SetAnchor(RIGHT, ui.healthBar, RIGHT, -3, 0)
        ui.infoRightLabel:SetWidth(0)
        ui.infoRightLabel:SetHeight(healthH)
        SetHiddenIfChanged(ui.infoRightLabel, not hasRight)

        ui.nameLabel:SetFont(mainFont)
        ui.nameLabel:SetHeight(nameH)

        ui.infoUnderLabel:SetFont(underFont)
        ui.infoUnderLabel:SetHeight(underH)
        SetHiddenIfChanged(ui.infoUnderLabel, not hasUnder)

        local ultTopY = math_floor((cardH - ultSize) * 0.5)
        local ult2X = -pad
        local ult1X = -(pad + ultSize + ultGap)

        ui.ult2Box:ClearAnchors()
        ui.ult2Box:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, ult2X, ultTopY)
        ui.ult2Box:SetDimensions(ultSize, ultSize)

        ui.ult1Box:ClearAnchors()
        ui.ult1Box:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, ult1X, ultTopY)
        ui.ult1Box:SetDimensions(ultSize, ultSize)

        ui.healthWidth = barsW
        ui.healthHeight = healthH
        ui.nameHeight = nameH
        ui.underHeight = underH
        ui.smallIconSize = smallIconSz
        ui.ultBoxSize = ultSize

        ui.lastVisualPos = -1
        ui.lastUltReady = nil
        ui.lastShieldW = -1
        ui.lastTraumaW = -1
        ui.lastUlt1ShadeH = -1
        ui.lastUlt2ShadeH = -1
        ui.lastIconLayoutState = -1
        ui.lastInfoUnder = nil
        ui.lastInfoRight = nil
        ui.lastInfoUnderColorKey = -1
        ui.lastInfoRightColorKey = -1
        ui.lastClassTex = nil
        ui.lastRoleTex = nil
        ui.lastNameColorKey = -1
    end

    UpdateSlotPositions(true)
end

function UI.ApplySummaryVisuals()
    local ui = AeternalGroupTools.summaryUI
    local cfg = AeternalGroupTools.savedVars.ultSummary
    if not ui or not cfg then return end

    local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.9
    ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
    SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

    local br, bg, bb, ba = GetRGBA(cfg.borderColor, 0.95, 0.80, 0.15, 1)
    local padL, padR = UI.ApplySideBorders(ui.container, ui.borderBarA, ui.borderBarB, cfg.borderPosition or "Left", br, bg, bb, ba)
    ui.padL = padL
    ui.padR = padR

    ui.label:SetFont(BuildFontString(cfg.font, cfg.fontSize or 19, cfg.fontStyle))
    ui.label:ClearAnchors()
    ui.label:SetAnchor(CENTER, ui.container, CENTER, (padL - padR) * 0.5, 0)

    ui.container:ClearAnchors()
    ui.container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)
    ui.container:SetHeight(cfg.height or 24)

    ui.lastFlagsKey = -1
    ui.lastPushReady = nil
    ui.lastWidth = -1
end

function UI.ApplyCustomTrackersVisuals()
    local rootUI = AeternalGroupTools.customRootUI
    local cfg = AeternalGroupTools.savedVars.customTrackers
    if not rootUI or not cfg then return end

    UI.RebuildCustomTrackersMetadata()

    local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.9
    local br, bg, bb, ba = GetRGBA(cfg.borderColor, 0.25, 0.80, 0.70, 1)
    local fontStr = BuildFontString(cfg.font, cfg.fontSize or 15, cfg.fontStyle)
    local slotW = cfg.slotWidth or 115
    local slotH = cfg.slotHeight or 34
    local gap = cfg.spacing or 6
    local isVertical = (cfg.layout == "Vertical")
    local iconSz = math_max(16, slotH - 8)

    local activeIdx = 0
    for i = 1, MAX_CUSTOM_TRACKERS do
        local entry = cfg.entries[i]
        local ui = AeternalGroupTools.customTrackersUI[i]
        local isOn = entry and entry.enabled

        if isOn then
            activeIdx = activeIdx + 1
            ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
            SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

            local padL, padR = UI.ApplySideBorders(ui.box, ui.borderBarA, ui.borderBarB, cfg.borderPosition or "Left", br, bg, bb, ba)

            ui.box:ClearAnchors()
            if isVertical then
                ui.box:SetAnchor(TOPLEFT, rootUI.container, TOPLEFT, 0, (activeIdx - 1) * (slotH + gap))
            else
                ui.box:SetAnchor(TOPLEFT, rootUI.container, TOPLEFT, (activeIdx - 1) * (slotW + gap), 0)
            end
            ui.box:SetDimensions(slotW, slotH)

            ui.icon:ClearAnchors()
            ui.icon:SetAnchor(LEFT, ui.box, LEFT, padL, 0)
            ui.icon:SetDimensions(iconSz, iconSz)

            ui.label:SetFont(fontStr)
            ui.label:ClearAnchors()
            ui.label:SetAnchor(LEFT, ui.icon, RIGHT, 4, 0)
            ui.label:SetAnchor(RIGHT, ui.box, RIGHT, -padR, 0)
            ui.label:SetHeight(slotH)

            ui.lastMatchedReady = -1
            ui.lastMatchedTotal = -1
            ui.lastIcon = nil
            ui.lastReadyState = nil
            SetHiddenIfChanged(ui.box, false)
        else
            SetHiddenIfChanged(ui.box, true)
        end
    end

    if activeIdx > 0 then
        local totalW = isVertical and slotW or ((activeIdx * slotW) + ((activeIdx - 1) * gap))
        local totalH = isVertical and ((activeIdx * slotH) + ((activeIdx - 1) * gap)) or slotH
        rootUI.container:ClearAnchors()
        rootUI.container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)
        rootUI.container:SetDimensions(totalW, totalH)
    end
end

function UI.ApplyScreenAlertsVisuals()
    local cfg = AeternalGroupTools.savedVars.alert
    local root = AeternalGroupTools.screenAlertsRoot
    if not cfg or not root then return end

    root:ClearAnchors()
    root:SetAnchor(CENTER, GuiRoot, CENTER, cfg.screenX or 0, cfg.screenY or -180)

    local fontSize = cfg.screenFontSize or 26
    local fontStr = BuildFontString(cfg.screenFont, fontSize, cfg.screenFontStyle)
    local lineH = fontSize + 12
    local tr, tg, tb, ta = GetRGBA(cfg.screenTextColor, 1, 0.22, 0.22, 1)
    local br, bg, bb, ba = GetRGBA(cfg.color, 1, 0.20, 0.20, 1)
    local showFrame = (cfg.screenShowFrame == true)
    local bgOpacity = (cfg.screenBgOpacity ~= nil) and cfg.screenBgOpacity or 0.8

    for i = 1, MAX_SCREEN_ALERTS do
        local ui = AeternalGroupTools.screenAlertsUI[i]
        ui.box:SetHeight(lineH)
        SetHiddenIfChanged(ui.outerHolder, not showFrame)
        if showFrame then
            ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
            SetHiddenIfChanged(ui.bg, bgOpacity <= 0)
            local padL, padR = UI.ApplySideBorders(ui.box, ui.borderBarA, ui.borderBarB, cfg.screenBorderPosition or "Left & Right", br, bg, bb, ba)
            ui.padL = padL
            ui.padR = padR
        else
            SetHiddenIfChanged(ui.bg, true)
            SetHiddenIfChanged(ui.borderBarA, true)
            SetHiddenIfChanged(ui.borderBarB, true)
            ui.padL = 4
            ui.padR = 4
        end

        ui.label:SetFont(fontStr)
        ui.label:SetColor(tr, tg, tb, ta)
        ui.label:ClearAnchors()
        ui.label:SetAnchor(CENTER, ui.box, CENTER, (ui.padL - ui.padR) * 0.5, 0)
        ui.lastText = nil
        ui.lastWidth = -1
        ui.lastRowIndex = -1
    end
end

function UI.ApplyCombatIndicatorVisuals()
    local ui = AeternalGroupTools.combatUI
    local cfg = AeternalGroupTools.savedVars.combatIndicator
    if not ui or not cfg then return end

    local fontSize = cfg.fontSize or 20
    local boxH = fontSize + 10
    ui.container:ClearAnchors()
    ui.container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x or 0, cfg.y or -250)
    ui.container:SetHeight(boxH)

    local showFrame = (cfg.showFrame == true)
    SetHiddenIfChanged(ui.outerHolder, not showFrame)
    if showFrame then
        local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.8
        ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
        SetHiddenIfChanged(ui.bg, bgOpacity <= 0)
        local padL, padR = UI.ApplySideBorders(ui.container, ui.borderBarA, ui.borderBarB, cfg.borderPosition or "Left", 1, 1, 1, 1)
        ui.padL = padL
        ui.padR = padR
    else
        SetHiddenIfChanged(ui.bg, true)
        SetHiddenIfChanged(ui.borderBarA, true)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.padL = 4
        ui.padR = 4
    end

    ui.label:SetFont(BuildFontString(cfg.font, fontSize, cfg.fontStyle))
    ui.label:ClearAnchors()
    ui.label:SetAnchor(CENTER, ui.container, CENTER, (ui.padL - ui.padR) * 0.5, 0)

    ui.lastState = nil
    ui.lastWidth = -1
end

function UI.ApplyLeaderMarkerVisuals()
    local cfg = AeternalGroupTools.savedVars.leaderMarker
    if not cfg then return end

    local r, g, b, a = GetRGBA(cfg.color, 0, 1, 1, 0.85)

    local m = AeternalGroupTools.marker3D
    if m then
        local texPath = CFG.MARKER_TEXTURES[cfg.style] or CFG.MARKER_TEXTURES["Glow Arrow"]
        if m.lastTexture ~= texPath then
            m.tex:SetTexture(texPath)
            m.lastTexture = texPath
        end
        m.tex:SetColor(r, g, b, a)
        local scale = cfg.scale or 1.6
        m.tex:Set3DLocalDimensions(m.baseSize * scale, m.baseSize * scale)
        m.tex:Set3DRenderSpaceUsesDepthBuffer(not cfg.throughWalls)
    end

    local g3d = AeternalGroupTools.ground3D
    if g3d then
        local groundTexPath = CFG.GROUND_TEXTURES[cfg.groundStyle] or CFG.GROUND_TEXTURES["Glow Arrow"]
        if g3d.lastTexture ~= groundTexPath then
            g3d.arrowTex:SetTexture(groundTexPath)
            g3d.lastTexture = groundTexPath
        end
        g3d.arrowTex:SetColor(r, g, b, a)
        g3d.arrowTex:SetTransformScale(cfg.groundScale or 0.8)
        g3d.arrowDiv:SetTransformOffset(0, -(cfg.groundRadius or 1.2), 0)
        g3d.lastDistColorKey = -1
    end
end

function UI.ApplyBeams3DVisuals()
    local cfg = AeternalGroupTools.savedVars.alert
    if not cfg then return end

    local w = cfg.beamWidth or 4.0
    local h = cfg.beamHeight or 60
    local useDepth = not (cfg.beamThroughWalls == true)

    for i = 1, MAX_GROUP_SLOTS do
        local b = AeternalGroupTools.beams3D[i]
        if b then
            b.tex:Set3DLocalDimensions(w, h)
            b.tex:Set3DRenderSpaceUsesDepthBuffer(useDepth)
            b.lastColorKey = -1
        end
    end

    local tb = AeternalGroupTools.testBeam3D
    if tb then
        tb.tex:Set3DLocalDimensions(w, h)
        tb.tex:Set3DRenderSpaceUsesDepthBuffer(useDepth)
        tb.lastColorKey = -1
    end
end

local function GetBeamColorByKey(colorKey)
    local cfg = AeternalGroupTools.savedVars.alert
    local cols = cfg and cfg.beamColors
    local alpha = (cfg and cfg.beamOpacity) or 1.0

    if colorKey == 1 then
        local r, g, b = GetRGBA(cols and cols.dead, 1.00, 0.12, 0.12, 1)
        return r, g, b, alpha
    elseif colorKey == 2 then
        local r, g, b = GetRGBA(cols and cols.leader, 0.72, 0.20, 1.00, 1)
        return r, g, b, alpha
    elseif colorKey == 3 then
        local r, g, b = GetRGBA(cols and cols.healer, 1.00, 0.88, 0.15, 1)
        return r, g, b, alpha
    elseif colorKey == 4 then
        local r, g, b = GetRGBA(cols and cols.tank, 0.15, 0.50, 1.00, 1)
        return r, g, b, alpha
    elseif colorKey == 5 then
        local r, g, b = GetRGBA(cols and cols.dd, 1.00, 0.48, 0.08, 1)
        return r, g, b, alpha
    end
    return 1, 1, 1, alpha
end

local function TestBeamRoleToKey(roleStr)
    if roleStr == "Dead" then return 1 end
    if roleStr == "Leader" then return 2 end
    if roleStr == "Healer" then return 3 end
    if roleStr == "Tank / Shielder" then return 4 end
    if roleStr == "DD" then return 5 end
    return 0
end

-- ============================================================================
-- RENDU DES CARTES JOUEURS, ALERTES ÉCRAN, COMPTEURS & INDICATEUR COMBAT
-- ============================================================================

local function ComputeUltReadyForSlot(d)
    if not d.hasUltData or not d.isOnline then return false end
    local cost
    if d.hasBarSync or d.isPlayer then
        cost = ResolveEffectiveUltCost(d, d.isBackbar)
    else
        cost = ResolveEffectiveUltCost(d, false)
        if cost <= 0 then
            cost = ResolveEffectiveUltCost(d, true)
        end
    end
    if not cost or cost <= 0 then return false end
    return d.ultValue >= cost
end

local function CheckSlotCriticalAlert(d)
    if not IsTextAlertEnabled() then return false end
    local alertCfg = AeternalGroupTools.savedVars.alert
    if not d.active or not d.isOnline or d.isDead then return false end
    if d.hpPct <= 0 or d.hpPct > (alertCfg.threshold or 50) then return false end

    if alertCfg.monitorLeader and d.isLeader then return true end
    if alertCfg.monitorHealer and d.role == ROLE_HEAL then return true end
    if alertCfg.monitorTank and d.role == ROLE_TANK then return true end
    if alertCfg.monitorDD and d.role == ROLE_DPS then return true end
    return false
end

local function ComputeBeamColorKeyForSlot(d)
    if not IsBeamAlertEnabled() then return 0 end
    if not d.active or d.isPlayer or not d.isOnline then return 0 end
    local alertCfg = AeternalGroupTools.savedVars.alert

    if d.isDead then
        return alertCfg.beamShowDead and 1 or 0
    end

    if d.hpPct <= 0 or d.hpPct > (alertCfg.threshold or 50) then
        return 0
    end
    if alertCfg.monitorLeader and d.isLeader then return 2 end
    if alertCfg.monitorHealer and d.role == ROLE_HEAL then return 3 end
    if alertCfg.monitorTank and d.role == ROLE_TANK then return 4 end
    if alertCfg.monitorDD and d.role == ROLE_DPS then return 5 end
    return 0
end

local function ComputeInfoLine(mode, d, ui, displayHp, displayMax, effCost1, effCost2)
    if mode == "Hidden" then
        return "", 0
    elseif mode == "Health Percent" then
        return GetCachedPctStr(d.hpPct), 1
    elseif mode == "Health (Current / Max)" then
        return GetCompactHealthPair(ui, displayHp, displayMax), 1
    elseif mode == "Ult Points" then
        return d.hasUltData and GetCachedUltNumStr(d.ultValue) or "", 2
    elseif mode == "Ult Percent" then
        if d.hasUltData then
            local refCost = (d.hasBarSync or d.isPlayer)
                and (d.isBackbar and effCost2 or effCost1)
                or ((effCost1 > 0) and effCost1 or effCost2)
            local pct = (refCost > 0) and math_min(100, math_floor((d.ultValue / refCost) * 100)) or 0
            return GetCachedPctStr(pct), 2
        end
        return "", 2
    end
    return "", 0
end

local function ApplyValueLabelColor(label, colorKey, colCfg)
    if colorKey == 1 then
        local r, g, b, a = GetRGBA(colCfg.healthText, 1.00, 0.28, 0.28, 1)
        label:SetColor(r, g, b, a)
    elseif colorKey == 2 then
        local r, g, b, a = GetRGBA(colCfg.ultText, 1.00, 1.00, 1.00, 1)
        label:SetColor(r, g, b, a)
    else
        label:SetColor(1, 1, 1, 1)
    end
end

local function RenderSingleSlot(slotIndex)
    local d = AeternalGroupTools.slotData[slotIndex]
    local ui = AeternalGroupTools.slotsUI[slotIndex]
    if not d or not ui then return end

    if not d.active then
        local hadBeam = (d.beamColorKey ~= 0)
        d.isCritical = false
        d.beamColorKey = 0
        SetHiddenIfChanged(ui.alertBorder.holder, true)
        SetHiddenIfChanged(ui.alertFlash, true)
        SetHiddenIfChanged(ui.container, true)
        if hadBeam then Update3DLoopState() end
        return
    end

    SetHiddenIfChanged(ui.container, false)

    local cfg = AeternalGroupTools.savedVars.groupFrame
    local col = AeternalGroupTools.savedVars.colors
    local gen = AeternalGroupTools.savedVars.general

    local effCost1 = ResolveEffectiveUltCost(d, false)
    local effCost2 = ResolveEffectiveUltCost(d, true)

    -- 1. Disponibilité ultime & couleur de la barre de vie (Rouge -> Vert sur ultime barre active)
    local isUltReady = ComputeUltReadyForSlot(d)
    d.isUltReady = isUltReady
    if ui.lastUltReady ~= isUltReady then
        ui.lastUltReady = isUltReady
        if isUltReady then
            local r, g, b, a = GetRGBA(col.ultReady, 0.15, 0.80, 0.25, 1)
            SetBarSolidColor(ui.healthBar, r, g, b, a)
        else
            local r, g, b, a = GetRGBA(col.health, 0.85, 0.15, 0.15, 1)
            SetBarSolidColor(ui.healthBar, r, g, b, a)
        end
    end

    -- 2. Barre de vie
    local displayHp = (d.isOnline and not d.isDead) and d.hp or 0
    local displayMax = (d.hpMax and d.hpMax > 0) and d.hpMax or 1
    if ui.lastHp ~= displayHp or ui.lastHpMax ~= displayMax then
        ui.lastHp = displayHp
        ui.lastHpMax = displayMax
        ui.healthBar:SetMinMax(0, displayMax)
        ui.healthBar:SetValue(displayHp)
    end

    -- 3. Bouclier & Trauma
    local shieldW = 0
    if d.isOnline and not d.isDead and d.shield > 0 then
        shieldW = math_max(2, math_floor(math_min(1, d.shield / displayMax) * ui.healthWidth))
    end
    if ui.lastShieldW ~= shieldW then
        ui.lastShieldW = shieldW
        if shieldW > 0 then
            ui.shieldBar:SetWidth(shieldW)
            SetHiddenIfChanged(ui.shieldBar, false)
        else
            SetHiddenIfChanged(ui.shieldBar, true)
        end
    end

    local traumaW = 0
    if d.isOnline and not d.isDead and d.trauma > 0 then
        traumaW = math_max(2, math_floor(math_min(1, d.trauma / displayMax) * ui.healthWidth))
    end
    if ui.lastTraumaW ~= traumaW then
        ui.lastTraumaW = traumaW
        if traumaW > 0 then
            ui.traumaBar:SetWidth(traumaW)
            SetHiddenIfChanged(ui.traumaBar, false)
        else
            SetHiddenIfChanged(ui.traumaBar, true)
        end
    end

    -- 4. Magicka & Stamina
    if cfg.showMagStam then
        local magVal = (d.isOnline and not d.isDead and d.hasResourceData) and d.magPct or 0
        if ui.lastMag ~= magVal then
            ui.lastMag = magVal
            ui.magBar:SetValue(magVal)
        end
        local stamVal = (d.isOnline and not d.isDead and d.hasResourceData) and d.stamPct or 0
        if ui.lastStam ~= stamVal then
            ui.lastStam = stamVal
            ui.stamBar:SetValue(stamVal)
        end
    end

    -- 5. Valeur sous le nom (gauche) + valeur à droite (grande taille)
    local underMode = cfg.infoUnderMode or "Health Percent"
    local rightMode = cfg.infoRightMode or "Ult Percent"
    local hasUnder = (underMode ~= "Hidden")
    local hasRight = (rightMode ~= "Hidden")

    local underText, underColorKey = "", 0
    local rightText, rightColorKey = "", 0

    if not d.isOnline then
        if hasRight then
            rightText = STR.OFFLINE
        elseif hasUnder then
            underText = STR.OFFLINE
        end
    elseif d.isDead then
        local statusTxt = (d.rezState == 2) and STR.ACCEPT or ((d.rezState == 1) and STR.REZ or STR.DEAD)
        local underIsUlt = (underMode == "Ult Percent" or underMode == "Ult Points")
        local rightIsUlt = (rightMode == "Ult Percent" or rightMode == "Ult Points")
        if hasUnder and not underIsUlt then
            underText = statusTxt
            if hasRight and rightIsUlt then
                rightText, rightColorKey = ComputeInfoLine(rightMode, d, ui, displayHp, displayMax, effCost1, effCost2)
            end
        elseif hasRight then
            rightText = statusTxt
            if hasUnder and underIsUlt then
                underText, underColorKey = ComputeInfoLine(underMode, d, ui, displayHp, displayMax, effCost1, effCost2)
            end
        elseif hasUnder then
            underText = statusTxt
        end
    else
        underText, underColorKey = ComputeInfoLine(underMode, d, ui, displayHp, displayMax, effCost1, effCost2)
        rightText, rightColorKey = ComputeInfoLine(rightMode, d, ui, displayHp, displayMax, effCost1, effCost2)
    end

    if ui.lastInfoUnder ~= underText then
        ui.lastInfoUnder = underText
        ui.infoUnderLabel:SetText(underText)
    end
    if ui.lastInfoRight ~= rightText then
        ui.lastInfoRight = rightText
        ui.infoRightLabel:SetText(rightText)
    end

    if ui.lastInfoUnderColorKey ~= underColorKey then
        ui.lastInfoUnderColorKey = underColorKey
        ApplyValueLabelColor(ui.infoUnderLabel, underColorKey, col)
    end
    if ui.lastInfoRightColorKey ~= rightColorKey then
        ui.lastInfoRightColorKey = rightColorKey
        ApplyValueLabelColor(ui.infoRightLabel, rightColorKey, col)
    end

    -- 6. Icône de classe (haut gauche), icône de rôle (bas gauche), couronne & ancrage anti-chevauchement
    local classTex = CFG.CLASS_ICONS[d.classId]
    local showClass = (cfg.showClassIcon ~= false) and (classTex ~= nil) and (classTex ~= CFG.TEX_BLANK)
    local roleTex = CFG.ROLE_ICONS[d.role]
    local showRole = cfg.showRoleIcon and (roleTex ~= nil)
    local showCrown = d.isLeader
    local hasLeftColumn = showClass or showRole

    local iconLayoutKey = (showClass and 1 or 0)
        + (showRole and 2 or 0)
        + (showCrown and 4 or 0)
        + ((showCrown and cfg.highlightLeader) and 8 or 0)
        + (hasUnder and 16 or 0)
        + (hasRight and 32 or 0)

    if ui.lastIconLayoutState ~= iconLayoutKey then
        ui.lastIconLayoutState = iconLayoutKey
        SetHiddenIfChanged(ui.classIcon, not showClass)
        SetHiddenIfChanged(ui.roleIcon, not showRole)
        SetHiddenIfChanged(ui.crownIcon, not showCrown)
        SetHiddenIfChanged(ui.leaderBorder.holder, not (showCrown and cfg.highlightLeader))

        local baseLeftPad = hasLeftColumn and (ui.smallIconSize + 3) or 3
        local nameLeftPad = baseLeftPad
        if showCrown then
            ui.crownIcon:ClearAnchors()
            if hasUnder then
                ui.crownIcon:SetAnchor(TOPLEFT, ui.healthBar, TOPLEFT, baseLeftPad, 1)
            else
                ui.crownIcon:SetAnchor(LEFT, ui.healthBar, LEFT, baseLeftPad, 0)
            end
            nameLeftPad = baseLeftPad + ui.smallIconSize + 2
        end

        ui.nameLabel:ClearAnchors()
        ui.infoUnderLabel:ClearAnchors()

        if hasUnder then
            ui.nameLabel:SetAnchor(TOPLEFT, ui.healthBar, TOPLEFT, nameLeftPad, 0)
            ui.infoUnderLabel:SetAnchor(BOTTOMLEFT, ui.healthBar, BOTTOMLEFT, baseLeftPad, 0)
            if hasRight then
                ui.nameLabel:SetAnchor(TOPRIGHT, ui.infoRightLabel, TOPLEFT, -4, 0)
                ui.infoUnderLabel:SetAnchor(BOTTOMRIGHT, ui.infoRightLabel, BOTTOMLEFT, -4, 0)
            else
                ui.nameLabel:SetAnchor(TOPRIGHT, ui.healthBar, TOPRIGHT, -3, 0)
                ui.infoUnderLabel:SetAnchor(BOTTOMRIGHT, ui.healthBar, BOTTOMRIGHT, -3, 0)
            end
        else
            ui.nameLabel:SetAnchor(LEFT, ui.healthBar, LEFT, nameLeftPad, 0)
            if hasRight then
                ui.nameLabel:SetAnchor(RIGHT, ui.infoRightLabel, LEFT, -4, 0)
            else
                ui.nameLabel:SetAnchor(RIGHT, ui.healthBar, RIGHT, -3, 0)
            end
        end
    end

    if showClass and ui.lastClassTex ~= classTex then
        ui.lastClassTex = classTex
        ui.classIcon:SetTexture(classTex)
    end

    if showRole and ui.lastRoleTex ~= roleTex then
        ui.lastRoleTex = roleTex
        ui.roleIcon:SetTexture(roleTex)
    end

    -- 7. Nom et couleur selon état
    if ui.lastName ~= d.displayName then
        ui.lastName = d.displayName
        ui.nameLabel:SetText(d.displayName)
    end

    local colorKey
    if not d.isOnline then
        colorKey = 4
    elseif d.isDead then
        if d.rezState == 2 then
            colorKey = 3
        elseif d.rezState == 1 then
            colorKey = 2
        else
            colorKey = 1
        end
    else
        colorKey = 0
    end

    if ui.lastNameColorKey ~= colorKey then
        ui.lastNameColorKey = colorKey
        if colorKey == 0 then
            ui.nameLabel:SetColor(1, 1, 1, 1)
        elseif colorKey == 1 then
            ui.nameLabel:SetColor(1, 0.18, 0.18, 1)
        elseif colorKey == 2 then
            ui.nameLabel:SetColor(1, 0.92, 0.15, 1)
        elseif colorKey == 3 then
            ui.nameLabel:SetColor(0.20, 1, 0.25, 1)
        else
            ui.nameLabel:SetColor(0.60, 0.60, 0.60, 0.85)
        end
    end

    -- 8. Les 2 icônes d'ultimes côte à côte + voile de charge
    local u1Tex = d.hasUltData and d.ult1Icon or CFG.TEX_BLANK
    local u2Tex = d.hasUltData and d.ult2Icon or CFG.TEX_BLANK

    if ui.lastUlt1Tex ~= u1Tex then
        ui.lastUlt1Tex = u1Tex
        ui.ult1Icon:SetTexture(u1Tex)
    end
    if ui.lastUlt2Tex ~= u2Tex then
        ui.lastUlt2Tex = u2Tex
        ui.ult2Icon:SetTexture(u2Tex)
    end

    local shade1H, shade2H = 0, 0
    if d.hasUltData and d.isOnline then
        if effCost1 > 0 then
            local ratio1 = math_min(1, d.ultValue / effCost1)
            shade1H = math_floor((1 - ratio1) * ui.ultBoxSize + 0.5)
        end
        if effCost2 > 0 then
            local ratio2 = math_min(1, d.ultValue / effCost2)
            shade2H = math_floor((1 - ratio2) * ui.ultBoxSize + 0.5)
        end
    end

    if ui.lastUlt1ShadeH ~= shade1H then
        ui.lastUlt1ShadeH = shade1H
        if shade1H > 0 then
            ui.ult1Shade:SetHeight(shade1H)
            SetHiddenIfChanged(ui.ult1Shade, false)
        else
            SetHiddenIfChanged(ui.ult1Shade, true)
        end
    end

    if ui.lastUlt2ShadeH ~= shade2H then
        ui.lastUlt2ShadeH = shade2H
        if shade2H > 0 then
            ui.ult2Shade:SetHeight(shade2H)
            SetHiddenIfChanged(ui.ult2Shade, false)
        else
            SetHiddenIfChanged(ui.ult2Shade, true)
        end
    end

    -- 9. Opacité (Offline / Autre zone / Hors de portée / Normal)
    local targetAlpha = 1.0
    if not d.isOnline then
        targetAlpha = gen.offlineAlpha or 0.40
    elseif not d.sameZone then
        targetAlpha = gen.otherZoneAlpha or 0.40
    elseif not d.inRange then
        targetAlpha = gen.outOfRangeAlpha or 0.45
    end

    if ui.lastAlpha ~= targetAlpha then
        ui.lastAlpha = targetAlpha
        ui.container:SetAlpha(targetAlpha)
    end

    -- 10. Alertes critiques HUD + état du rayon 3D
    local wasCritical = d.isCritical
    local nowCritical = CheckSlotCriticalAlert(d)
    d.isCritical = nowCritical
    if not nowCritical then
        SetHiddenIfChanged(ui.alertBorder.holder, true)
        SetHiddenIfChanged(ui.alertFlash, true)
    end
    if wasCritical ~= nowCritical then
        RefreshScreenAlerts()
        RefreshAlertPulseLoopState()
    end

    local prevBeamKey = d.beamColorKey
    local newBeamKey = ComputeBeamColorKeyForSlot(d)
    d.beamColorKey = newBeamKey
    if prevBeamKey ~= newBeamKey then
        Update3DLoopState()
    end
end

RefreshScreenAlerts = function()
    local alertCfg = AeternalGroupTools.savedVars.alert
    local root = AeternalGroupTools.screenAlertsRoot
    if not alertCfg or not root then return end

    if not IsTextAlertEnabled() or not alertCfg.screenAlertEnabled then
        SetHiddenIfChanged(root, true)
        return
    end

    local leaderCrit, healCrit, tankCrit, ddCrit = false, false, false, false
    local threshold = alertCfg.threshold or 50

    -- Priorité exclusive au Leader si monitorLeader est actif ; sinon suivi normal par rôle
    for i = 1, MAX_GROUP_SLOTS do
        local d = AeternalGroupTools.slotData[i]
        if d.active and d.isOnline and not d.isDead and d.hpPct > 0 and d.hpPct <= threshold then
            if alertCfg.monitorLeader and d.isLeader then
                leaderCrit = true
            elseif alertCfg.monitorHealer and d.role == ROLE_HEAL then
                healCrit = true
            elseif alertCfg.monitorTank and d.role == ROLE_TANK then
                tankCrit = true
            elseif alertCfg.monitorDD and d.role == ROLE_DPS then
                ddCrit = true
            end
        end
    end

    local tankWord = (AeternalGroupTools.savedVars.ultSummary.tankLabel == "Shielder") and "Shielder" or "Tank"
    local lineH = (alertCfg.screenFontSize or 26) + 12
    local gap = alertCfg.screenSpacing or 6
    local row = 0

    for idx = 1, MAX_SCREEN_ALERTS do
        local ui = AeternalGroupTools.screenAlertsUI[idx]
        local active = false
        local text = ""

        if idx == 1 and leaderCrit then
            active = true
            text = STR.LEADER_CRIT
        elseif idx == 2 and healCrit then
            active = true
            text = STR.HEALER_CRIT
        elseif idx == 3 and tankCrit then
            active = true
            text = (tankWord == "Shielder") and STR.SHIELDER_CRIT or STR.TANK_CRIT
        elseif idx == 4 and ddCrit then
            active = true
            text = STR.DD_CRIT
        end

        if active then
            row = row + 1
            if ui.lastText ~= text then
                ui.lastText = text
                ui.label:SetText(text)
                local w = math_max(180, math_floor(ui.label:GetTextWidth() + ui.padL + ui.padR + 18))
                if ui.lastWidth ~= w then
                    ui.lastWidth = w
                    ui.box:SetWidth(w)
                end
            end
            if ui.lastRowIndex ~= row then
                ui.lastRowIndex = row
                ui.box:ClearAnchors()
                ui.box:SetAnchor(TOP, root, TOP, 0, (row - 1) * (lineH + gap))
            end
            SetHiddenIfChanged(ui.box, false)
        else
            ui.lastRowIndex = -1
            SetHiddenIfChanged(ui.box, true)
        end
    end

    SetHiddenIfChanged(root, row == 0)
end

RefreshCombatIndicator = function()
    local ui = AeternalGroupTools.combatUI
    local cfg = AeternalGroupTools.savedVars.combatIndicator
    if not ui or not cfg then return end

    if not cfg.enabled then
        SetHiddenIfChanged(ui.container, true)
        return
    end

    local inCombat = AeternalGroupTools.previewMode and true or AeternalGroupTools.inCombat
    if cfg.onlyInCombat and not inCombat and not AeternalGroupTools.previewMode then
        SetHiddenIfChanged(ui.container, true)
        return
    end

    SetHiddenIfChanged(ui.container, false)

    if ui.lastState ~= inCombat then
        ui.lastState = inCombat
        local txt = inCombat and STR.IN_COMBAT or STR.NOT_IN_COMBAT
        ui.label:SetText(txt)

        local r, g, b, a
        if inCombat then
            r, g, b, a = GetRGBA(cfg.inCombatColor, 1, 0.2, 0.2, 1)
        else
            r, g, b, a = GetRGBA(cfg.outOfCombatColor, 0.2, 0.95, 0.25, 1)
        end

        ui.label:SetColor(r, g, b, a)
        if cfg.showFrame then
            ui.borderBarA:SetColor(r, g, b, a)
            ui.borderBarB:SetColor(r, g, b, a)
        end

        local newW = math_max(100, math_floor(ui.label:GetTextWidth() + ui.padL + ui.padR + 14))
        if ui.lastWidth ~= newW then
            ui.lastWidth = newW
            ui.container:SetWidth(newW)
        end
    end
end

RefreshAllSlotVisuals = function()
    UpdateSlotPositions(false)
    for i = 1, MAX_GROUP_SLOTS do
        RenderSingleSlot(i)
    end
    RefreshSummaryAndCustomTrackers()
    RefreshScreenAlerts()
    RefreshAlertPulseLoopState()
    RefreshCombatIndicator()
    Update3DLoopState()
end

RefreshSummaryAndCustomTrackers = function()
    local sumCfg = AeternalGroupTools.savedVars.ultSummary
    local sumUI = AeternalGroupTools.summaryUI

    local totalCount, totalReady = 0, 0
    local ddCount, ddReady = 0, 0
    local healCount, healReady = 0, 0
    local tankCount, tankReady = 0, 0

    for i = 1, MAX_GROUP_SLOTS do
        local d = AeternalGroupTools.slotData[i]
        if d.active then
            totalCount = totalCount + 1
            local ready = d.isUltReady
            if ready then totalReady = totalReady + 1 end

            if d.role == ROLE_DPS then
                ddCount = ddCount + 1
                if ready then ddReady = ddReady + 1 end
            elseif d.role == ROLE_HEAL then
                healCount = healCount + 1
                if ready then healReady = healReady + 1 end
            elseif d.role == ROLE_TANK then
                tankCount = tankCount + 1
                if ready then tankReady = tankReady + 1 end
            end
        end
    end

    if sumCfg.enabled and totalCount > 0 then
        SetHiddenIfChanged(sumUI.container, false)
        local flagsKey = (sumCfg.showDD and 1 or 0)
            + (sumCfg.showSupport and 2 or 0)
            + (sumCfg.showTank and 4 or 0)
            + ((sumCfg.tankLabel == "Shielder") and 8 or 0)

        if sumUI.lastTotalCount ~= totalCount
            or sumUI.lastTotalReady ~= totalReady
            or sumUI.lastDdCount ~= ddCount
            or sumUI.lastDdReady ~= ddReady
            or sumUI.lastHealCount ~= healCount
            or sumUI.lastHealReady ~= healReady
            or sumUI.lastTankCount ~= tankCount
            or sumUI.lastTankReady ~= tankReady
            or sumUI.lastFlagsKey ~= flagsKey then

            sumUI.lastTotalCount = totalCount
            sumUI.lastTotalReady = totalReady
            sumUI.lastDdCount = ddCount
            sumUI.lastDdReady = ddReady
            sumUI.lastHealCount = healCount
            sumUI.lastHealReady = healReady
            sumUI.lastTankCount = tankCount
            sumUI.lastTankReady = tankReady
            sumUI.lastFlagsKey = flagsKey

            local text = string_format(STR.ULTS_READY, totalReady, totalCount)
            if sumCfg.showDD then
                text = string_format("%s - DD %d/%d", text, ddReady, ddCount)
            end
            if sumCfg.showSupport then
                text = string_format("%s - Healer %d/%d", text, healReady, healCount)
            end
            if sumCfg.showTank then
                local tLbl = (sumCfg.tankLabel == "Shielder") and "Shielder" or "Tank"
                text = string_format("%s - %s %d/%d", text, tLbl, tankReady, tankCount)
            end

            sumUI.label:SetText(text)
            local textW = sumUI.label:GetTextWidth()
            local newW = math_max(140, math_floor(textW + sumUI.padL + sumUI.padR + 14))
            if sumUI.lastWidth ~= newW then
                sumUI.lastWidth = newW
                sumUI.container:SetWidth(newW)
            end
        end

        local isPushReady = sumCfg.pushReadyEnabled and (ddReady >= (sumCfg.pushReadyThreshold or 5))
        if sumUI.lastPushReady ~= isPushReady then
            sumUI.lastPushReady = isPushReady
            if isPushReady then
                local pr, pg, pb, pa = GetRGBA(sumCfg.pushReadyColor, 0.20, 1.00, 0.30, 1)
                sumUI.label:SetColor(pr, pg, pb, pa)
                sumUI.borderBarA:SetColor(pr, pg, pb, pa)
                sumUI.borderBarB:SetColor(pr, pg, pb, pa)
            else
                local tr, tg, tb, ta = GetRGBA(sumCfg.textColor, 1, 1, 1, 1)
                local br, bg, bb, ba = GetRGBA(sumCfg.borderColor, 0.95, 0.80, 0.15, 1)
                sumUI.label:SetColor(tr, tg, tb, ta)
                sumUI.borderBarA:SetColor(br, bg, bb, ba)
                sumUI.borderBarB:SetColor(br, bg, bb, ba)
            end
        end
    else
        SetHiddenIfChanged(sumUI.container, true)
    end

    local custCfg = AeternalGroupTools.savedVars.customTrackers
    local rootUI = AeternalGroupTools.customRootUI
    if not custCfg.enabled or totalCount == 0 then
        SetHiddenIfChanged(rootUI.container, true)
        return
    end

    local anyCustomActive = false
    local nr, ng, nb, na = GetRGBA(custCfg.textColor, 1, 1, 1, 1)
    local rr, rg, rb, ra = GetRGBA(custCfg.readyColor, 0.20, 0.95, 0.30, 1)

    for t = 1, MAX_CUSTOM_TRACKERS do
        local entry = custCfg.entries[t]
        local ui = AeternalGroupTools.customTrackersUI[t]
        if entry and entry.enabled then
            anyCustomActive = true
            local rawId = ui.rawId
            local normId = ui.normId
            local matchedTotal = 0
            local matchedReady = 0

            if rawId > 0 then
                for i = 1, MAX_GROUP_SLOTS do
                    local d = AeternalGroupTools.slotData[i]
                    if d.active and d.isOnline and d.hasUltData then
                        local match1 = (d.ult1ID == rawId or (normId > 0 and d.ult1ID == normId))
                        local match2 = (d.ult2ID == rawId or (normId > 0 and d.ult2ID == normId))
                        if match1 or match2 then
                            matchedTotal = matchedTotal + 1
                            local c1 = ResolveEffectiveUltCost(d, false)
                            local c2 = ResolveEffectiveUltCost(d, true)
                            local reqCost = match1 and c1 or c2
                            if match1 and match2 and c2 > 0 and (reqCost <= 0 or c2 < reqCost) then
                                reqCost = c2
                            end
                            if reqCost > 0 and d.ultValue >= reqCost then
                                matchedReady = matchedReady + 1
                            end
                        end
                    end
                end
            end

            if ui.lastIcon ~= ui.iconPath then
                ui.lastIcon = ui.iconPath
                ui.icon:SetTexture(ui.iconPath)
            end

            if ui.lastMatchedReady ~= matchedReady or ui.lastMatchedTotal ~= matchedTotal then
                ui.lastMatchedReady = matchedReady
                ui.lastMatchedTotal = matchedTotal
                ui.label:SetText(string_format("%s %d/%d", ui.shortName, matchedReady, matchedTotal))
            end

            local isAnyReady = (matchedReady > 0)
            if ui.lastReadyState ~= isAnyReady then
                ui.lastReadyState = isAnyReady
                if isAnyReady then
                    ui.label:SetColor(rr, rg, rb, ra)
                else
                    ui.label:SetColor(nr, ng, nb, na)
                end
            end
        end
    end

    SetHiddenIfChanged(rootUI.container, not anyCustomActive)
end

-- ============================================================================
-- LECTURE DES DONNÉES DU GROUPE (Natif + LGCS + LibGroupResources + ActiveBar)
-- ============================================================================

local function QueryShieldForUnit(unitTag)
    if not DoesUnitExist(unitTag) then return 0 end
    local statMit = STAT_MITIGATION or 2
    local statDef = STAT_DEFENSE or 1
    local val = GetUnitAttributeVisualizerEffectInfo(unitTag, ATTRIBUTE_VISUAL_POWER_SHIELDING, statMit, ATTRIBUTE_HEALTH, MECHANIC_HEALTH)
    if val and val > 0 then return val end
    val = GetUnitAttributeVisualizerEffectInfo(unitTag, ATTRIBUTE_VISUAL_POWER_SHIELDING, statDef, ATTRIBUTE_HEALTH, MECHANIC_HEALTH)
    return (val and val > 0) and val or 0
end

local function QueryTraumaForUnit(unitTag)
    if not DoesUnitExist(unitTag) then return 0 end
    local statMit = STAT_MITIGATION or 2
    local statNone = STAT_NONE or 0
    local val = GetUnitAttributeVisualizerEffectInfo(unitTag, ATTRIBUTE_VISUAL_TRAUMA, statMit, ATTRIBUTE_HEALTH, MECHANIC_HEALTH)
    if val and val > 0 then return val end
    if statNone ~= statMit then
        val = GetUnitAttributeVisualizerEffectInfo(unitTag, ATTRIBUTE_VISUAL_TRAUMA, statNone, ATTRIBUTE_HEALTH, MECHANIC_HEALTH)
    end
    return (val and val > 0) and val or 0
end

local function ApplyUltDataToSlot(slotIndex, ultData)
    local d = AeternalGroupTools.slotData[slotIndex]
    if not d or not d.active or not ultData then return end

    local u1 = ultData.ult1ID or 0
    local u2 = ultData.ult2ID or 0
    if u1 == 0 and u2 == 0 then
        d.hasUltData = false
        d.ultValue = 0
        d.ult1ID = 0
        d.ult2ID = 0
        d.ult1Cost = 0
        d.ult2Cost = 0
        d.ult1Icon = CFG.TEX_BLANK
        d.ult2Icon = CFG.TEX_BLANK
    else
        d.hasUltData = true
        d.ultValue = ultData.ultValue or 0
        d.ult1ID = u1
        d.ult2ID = u2
        d.ult1Cost = ultData.ult1Cost or 0
        d.ult2Cost = ultData.ult2Cost or 0
        d.ult1Icon = GetCachedUltIcon(u1)
        d.ult2Icon = GetCachedUltIcon(u2)
    end
end

local function PopulatePreviewData()
    AeternalGroupTools.groupActiveCount = MAX_GROUP_SLOTS
    for i = 1, MAX_GROUP_SLOTS do
        local p = PREVIEW_MEMBERS[i]
        local d = AeternalGroupTools.slotData[i]
        d.active = true
        d.charName = p.name
        d.displayName = p.name
        d.role = p.role
        d.classId = p.classId
        d.isLeader = p.isLeader
        d.isPlayer = (i == 1)
        d.isOnline = p.online
        d.isDead = p.dead
        d.rezState = p.rez
        d.inRange = p.inRange
        d.sameZone = p.sameZone
        d.hp = p.hp
        d.hpMax = p.hpMax
        d.hpPct = (p.hpMax > 0) and math_floor((p.hp / p.hpMax) * 100) or 0
        d.shield = p.shield
        d.trauma = p.trauma
        d.magPct = p.mag
        d.stamPct = p.stam
        d.hasResourceData = p.online
        d.ultValue = p.ultVal
        d.ult1ID = p.u1
        d.ult2ID = p.u2
        d.ult1Cost = p.c1
        d.ult2Cost = p.c2
        d.ult1Icon = p.i1
        d.ult2Icon = p.i2
        d.hasUltData = p.online and (p.u1 > 0 or p.u2 > 0)
        d.isBackbar = p.back
        d.hasBarSync = p.online
    end
    RefreshAllSlotVisuals()
end

RefreshGroupRoster = function()
    if AeternalGroupTools.previewMode then
        PopulatePreviewData()
        return
    end

    AeternalGroupTools.playerZone = GetUnitZone("player") or ""
    AeternalGroupTools.leaderUnitTag = GetGroupLeaderUnitTag()
    AeternalGroupTools.playerGroupTag = nil

    if not IsUnitGrouped("player") then
        ZO_ClearTable(CACHE.memberBarStateByName)
        for i = 1, MAX_GROUP_SLOTS do
            UI.ResetSlotData(AeternalGroupTools.slotData[i])
        end
        AeternalGroupTools.groupActiveCount = 0
        RefreshAllSlotVisuals()
        if AeternalGroupTools.Session and AeternalGroupTools.Session.OnGroupRosterUpdated then
            AeternalGroupTools.Session.OnGroupRosterUpdated()
        end
        if AeternalGroupTools.Inspect and AeternalGroupTools.Inspect.OnGroupRosterUpdated then
            AeternalGroupTools.Inspect.OnGroupRosterUpdated()
        end
        return
    end

    local activePair = GetActiveWeaponPairInfo()
    local playerIsBackbar = (activePair == WEAPON_PAIR_BACKUP)
    local activeCount = 0

    for i = 1, MAX_GROUP_SLOTS do
        local tag = CACHE.groupUnitTags[i]
        local d = AeternalGroupTools.slotData[i]

        if DoesUnitExist(tag) then
            activeCount = activeCount + 1
            local newCharName = GetUnitName(tag) or ""
            if not d.active or d.charName ~= newCharName then
                UI.ResetSlotData(d)
                d.charName = newCharName
            end

            d.active = true
            d.displayName = GetDisplayNameForUnit(tag)
            d.role = GetGroupMemberSelectedRole(tag) or ROLE_NONE
            d.classId = GetUnitClassId(tag) or 0
            d.isLeader = IsUnitGroupLeader(tag)
            d.isPlayer = AreUnitsEqual(tag, "player")
            d.isOnline = IsUnitOnline(tag)
            d.isDead = IsUnitDead(tag)
            d.inRange = IsUnitInGroupSupportRange(tag)

            local uZone = GetUnitZone(tag) or ""
            d.sameZone = (AeternalGroupTools.playerZone == "" or uZone == "" or uZone == AeternalGroupTools.playerZone)

            if d.isPlayer then
                AeternalGroupTools.playerGroupTag = tag
                d.isBackbar = playerIsBackbar
                d.hasBarSync = true
            elseif CACHE.memberBarStateByName[newCharName] ~= nil then
                d.isBackbar = CACHE.memberBarStateByName[newCharName]
                d.hasBarSync = true
            end

            if d.isDead then
                if DoesUnitHaveResurrectPending(tag) then
                    d.rezState = 2
                elseif IsUnitBeingResurrected(tag) then
                    d.rezState = 1
                else
                    d.rezState = 0
                end
                d.hp = 0
                d.hpPct = 0
                d.shield = 0
                d.trauma = 0
            else
                d.rezState = 0
                local curHp, maxHp, effHp = GetUnitPower(tag, MECHANIC_HEALTH)
                local realMax = (effHp and effHp > 0) and effHp or ((maxHp and maxHp > 0) and maxHp or 1)
                d.hp = curHp or 0
                d.hpMax = realMax
                d.hpPct = math_floor((d.hp / realMax) * 100)
                d.shield = QueryShieldForUnit(tag)
                d.trauma = QueryTraumaForUnit(tag)
            end

            if AeternalGroupTools.lgcs then
                local ultData = AeternalGroupTools.lgcs:GetUnitULT(tag)
                if ultData then
                    ApplyUltDataToSlot(i, ultData)
                end
            end

            if d.isPlayer then
                local curM, maxM, effM = GetUnitPower("player", MECHANIC_MAGICKA)
                local realMaxM = (effM and effM > 0) and effM or ((maxM and maxM > 0) and maxM or 1)
                local curS, maxS, effS = GetUnitPower("player", MECHANIC_STAMINA)
                local realMaxS = (effS and effS > 0) and effS or ((maxS and maxS > 0) and maxS or 1)
                local curU = GetUnitPower("player", MECHANIC_ULTIMATE)
                d.hasResourceData = true
                d.magPct = (curM or 0) / realMaxM
                d.stamPct = (curS or 0) / realMaxS
                if d.hasUltData and curU then
                    d.ultValue = math_max(0, math_min(500, curU))
                end
            elseif AeternalGroupTools.groupResources then
                local _, _, magPct = AeternalGroupTools.groupResources:GetMagicka(tag)
                local _, _, stamPct = AeternalGroupTools.groupResources:GetStamina(tag)
                if magPct ~= nil or stamPct ~= nil then
                    d.hasResourceData = true
                    if magPct ~= nil then d.magPct = magPct end
                    if stamPct ~= nil then d.stamPct = stamPct end
                end
            end
        else
            if d.active then
                UI.ResetSlotData(d)
            end
        end
    end

    AeternalGroupTools.groupActiveCount = activeCount
    RefreshAllSlotVisuals()
    if AeternalGroupTools.Session and AeternalGroupTools.Session.OnGroupRosterUpdated then
        AeternalGroupTools.Session.OnGroupRosterUpdated()
    end
    if AeternalGroupTools.Inspect and AeternalGroupTools.Inspect.OnGroupRosterUpdated then
        AeternalGroupTools.Inspect.OnGroupRosterUpdated()
    end
end

-- ============================================================================
-- PROTOCOLE LIBGROUPBROADCAST : SYNCHRO DE LA BARRE ACTIVE (Zéro allocation)
-- ============================================================================

local function SendActiveBarState(requestSync, explicitIsBackbar)
    local proto = AeternalGroupTools.activeBarProtocol
    if not proto or not IsUnitGrouped("player") then return end

    local isBack = explicitIsBackbar
    if isBack == nil then
        local activePair = GetActiveWeaponPairInfo()
        isBack = (activePair == WEAPON_PAIR_BACKUP)
    end
    CACHE.reusableBarPayload.isBackbar = (isBack == true)
    CACHE.reusableBarPayload.requestSync = (requestSync == true)
    proto:Send(CACHE.reusableBarPayload)
end

local function FlushBarSyncReply()
    AeternalGroupTools.barSyncPending = false
    SendActiveBarState(false, nil)
end

function Events.OnActiveBarReceived(unitTag, data)
    if not data then return end
    -- Le joueur local gère déjà sa propre barre instantanément
    if AreUnitsEqual(unitTag, "player") then return end

    if data.requestSync then
        if not AeternalGroupTools.barSyncPending then
            AeternalGroupTools.barSyncPending = true
            zo_callLater(FlushBarSyncReply, 400)
        end
    end

    local isBack = (data.isBackbar == true)
    local charName = GetUnitName(unitTag)
    if charName and charName ~= "" then
        CACHE.memberBarStateByName[charName] = isBack
    end

    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    d.isBackbar = isBack
    d.hasBarSync = true
    if not AeternalGroupTools.previewMode then
        RenderSingleSlot(idx)
        RefreshSummaryAndCustomTrackers()
    end
end

function Events.SetupActiveBarProtocol()
    if not LibGroupBroadcast then return end
    local ok, handler = pcall(function()
        return LibGroupBroadcast:RegisterHandler(ADDON_NAME)
    end)
    if not ok or not handler then return end
    AeternalGroupTools.lgbHandler = handler

    handler:SetDisplayName("Aeternal Group Tools")
    handler:SetDescription(T(
        "Shares active weapon bar, outing stats, and build inspection for Aeternal Leads.",
        "Partage la barre active, les stats de sortie et l'inspection de build pour les Leads Æternal."
    ))

    local okProto, proto = pcall(function()
        local p = handler:DeclareProtocol(CFG.PROTOCOL_ID_ACTIVE_BAR, "AeternalActiveBar")
        p:AddField(LibGroupBroadcast.CreateFlagField("isBackbar", { defaultValue = false }))
        p:AddField(LibGroupBroadcast.CreateFlagField("requestSync", { defaultValue = false }))
        p:OnData(Events.OnActiveBarReceived)
        p:Finalize({ isRelevantInCombat = true })
        return p
    end)
    if okProto and proto then
        AeternalGroupTools.activeBarProtocol = proto
    end
end

-- ============================================================================
-- BOUCLE 3D UNIQUE : FLÈCHE LEADER + FLÈCHE AU SOL + RAYONS LUMINEUX LOW HP / DEAD
-- ============================================================================

local function IsBaseHudSceneHidden()
    if AeternalGroupTools.previewMode then return false end
    if IsReticleHidden() then return true end
    if SCENE_MANAGER then
        if SCENE_MANAGER:IsShowing("battleground_scoreboard") then return true end
        if not SCENE_MANAGER:IsShowing("hud")
            and not SCENE_MANAGER:IsShowing("gamepad_hud")
            and not SCENE_MANAGER:IsShowing("gamepad_hud_scene") then
            return true
        end
    end
    return false
end

local function GetLeaderMarkerTargetTag()
    if AeternalGroupTools.previewMarkerOnSelf then
        return "player"
    end
    local cfg = AeternalGroupTools.savedVars.leaderMarker
    if not cfg or (not cfg.enabled and not cfg.groundArrowEnabled and not cfg.showDistanceText) then
        return nil
    end
    if IsActiveWorldBattleground() or IsUnitInDungeon("player") then return nil end
    if cfg.pvpOnly and not IsInAvAZone() then return nil end
    if not IsUnitGrouped("player") then return nil end
    if IsUnitGroupLeader("player") then return nil end

    local leaderTag = AeternalGroupTools.leaderUnitTag or GetGroupLeaderUnitTag()
    if not leaderTag or leaderTag == "" or not DoesUnitExist(leaderTag) then return nil end
    if not IsUnitOnline(leaderTag) then return nil end
    return leaderTag
end

local function IsBeamZoneAllowed()
    if IsActiveWorldBattleground() or IsUnitInDungeon("player") then return false end
    local cfg = AeternalGroupTools.savedVars.alert
    if cfg and cfg.beamPvpOnly and not IsInAvAZone() then return false end
    return true
end

local function HasAnyActiveGroupBeam()
    if AeternalGroupTools.previewMode then return false end
    if not IsBeamAlertEnabled() or not IsBeamZoneAllowed() or not IsUnitGrouped("player") then
        return false
    end
    for i = 1, MAX_GROUP_SLOTS do
        local d = AeternalGroupTools.slotData[i]
        if d.active and not d.isPlayer and d.beamColorKey > 0 then
            return true
        end
    end
    return false
end

local function UpdateSingleBeamPosition(beamObj, unitTag, colorKey, heading, halfHeight)
    local zoneId, wx, wy, wz = GetUnitRawWorldPosition(unitTag)
    if not zoneId or zoneId == 0 or not wx or (wx == 0 and wy == 0 and wz == 0) then
        SetHiddenIfChanged(beamObj.tex, true)
        return
    end

    if beamObj.lastColorKey ~= colorKey then
        beamObj.lastColorKey = colorKey
        local r, g, b, a = GetBeamColorByKey(colorKey)
        beamObj.tex:SetColor(r, g, b, a)
    end

    local rx, ry, rz = WorldPositionToGuiRender3DPosition(wx, wy, wz)
    beamObj.tex:Set3DRenderSpaceOrientation(0, heading, 0)
    beamObj.tex:Set3DRenderSpaceOrigin(rx, ry + halfHeight, rz)
    SetHiddenIfChanged(beamObj.tex, false)
end

local function On3DUpdateTick()
    local hudHidden = IsReticleHidden()
        or (SCENE_MANAGER and not SCENE_MANAGER:IsShowing("hud")
            and not SCENE_MANAGER:IsShowing("gamepad_hud")
            and not SCENE_MANAGER:IsShowing("gamepad_hud_scene"))

    local isSelfMarkerTest = AeternalGroupTools.previewMarkerOnSelf
    local testBeamKey = TestBeamRoleToKey(AeternalGroupTools.testBeamRole)
    local leaderTag = (isSelfMarkerTest or not hudHidden) and GetLeaderMarkerTargetTag() or nil
    local allowGroupBeams = (not hudHidden) and (not AeternalGroupTools.previewMode)
        and IsBeamAlertEnabled() and IsBeamZoneAllowed() and IsUnitGrouped("player")

    local heading = GetPlayerCameraHeading()
    if heading > math_pi then
        heading = heading - (2 * math_pi)
    end

    local m = AeternalGroupTools.marker3D
    local g3d = AeternalGroupTools.ground3D
    if leaderTag and m and g3d then
        local cfg = AeternalGroupTools.savedVars.leaderMarker
        local zoneId, wx, wy, wz = GetUnitRawWorldPosition(leaderTag)
        if zoneId and zoneId ~= 0 and wx and not (wx == 0 and wy == 0 and wz == 0) then
            if cfg.enabled or isSelfMarkerTest then
                local rx, ry, rz = WorldPositionToGuiRender3DPosition(wx, wy, wz)
                local offsetY = m.baseOffsetY + (cfg.verticalOffset or 2.4)
                m.tex:Set3DRenderSpaceOrientation(0, heading, 0)
                m.tex:Set3DRenderSpaceOrigin(rx, ry + offsetY, rz)
                SetHiddenIfChanged(m.tex, false)
            else
                SetHiddenIfChanged(m.tex, true)
            end

            if cfg.groundArrowEnabled or cfg.showDistanceText then
                local pZoneId, px, py, pz = GetUnitRawWorldPosition("player")
                if pZoneId and pZoneId ~= 0 and px then
                    local tx, ty, tz = wx, wy, wz
                    if isSelfMarkerTest then
                        tx = px
                        ty = py
                        tz = pz + 1200
                    end

                    local distCm = zo_distance3D(px, py, pz, tx, ty, tz)
                    local distMeters = math_floor((distCm * 0.01) + 0.5)

                    local sx, sy, sz = GuiRender3DPositionToWorldPosition(0, 0, 0)
                    local ox = (px - sx) * 0.01
                    local oy = (py + g3d.verticalOffsetCm) * 0.01
                    local oz = (pz - sz) * 0.01

                    local yaw = math_atan2(tx - px, tz - pz)
                    g3d.root:SetTransformOffset(ox, oy, oz)
                    g3d.root:SetTransformRotation(-math_pi * 0.5, yaw, 0)
                    SetHiddenIfChanged(g3d.root, false)

                    local showArrow = cfg.groundArrowEnabled
                        and (isSelfMarkerTest or not cfg.hideGroundWhenClose or distMeters >= (cfg.hideGroundDistance or 5))
                    SetHiddenIfChanged(g3d.arrowDiv, not showArrow)

                    if cfg.showDistanceText then
                        SetHiddenIfChanged(g3d.textDiv, false)
                        g3d.textDiv:SetTransformRotation(math_pi * 0.5, 0, -yaw)

                        local fX, fY, fZ = GetCameraForward(SPACE_WORLD)
                        local camYaw = zo_atan2(fX, fZ) - math_pi
                        local camPitch = zo_atan2(fY, zo_sqrt((fX * fX) + (fZ * fZ)))
                        g3d.distLabel:SetTransformRotation(camPitch, camYaw, 0)

                        if g3d.lastDistMeters ~= distMeters then
                            g3d.lastDistMeters = distMeters
                            g3d.distLabel:SetText(GetCachedDistStr(distMeters))
                        end

                        local colorKey = 0
                        if cfg.distanceDynamicColor then
                            if distMeters < 15 then
                                colorKey = 1
                            elseif distMeters <= 28 then
                                colorKey = 2
                            else
                                colorKey = 3
                            end
                        end
                        if g3d.lastDistColorKey ~= colorKey then
                            g3d.lastDistColorKey = colorKey
                            if colorKey == 1 then
                                g3d.distLabel:SetColor(0.20, 1.00, 0.25, 1)
                            elseif colorKey == 2 then
                                g3d.distLabel:SetColor(1.00, 0.90, 0.15, 1)
                            elseif colorKey == 3 then
                                g3d.distLabel:SetColor(1.00, 0.20, 0.20, 1)
                            else
                                local r, g, b = GetRGBA(cfg.color, 1, 1, 1, 1)
                                g3d.distLabel:SetColor(r, g, b, 1)
                            end
                        end
                    else
                        SetHiddenIfChanged(g3d.textDiv, true)
                    end
                else
                    SetHiddenIfChanged(g3d.root, true)
                end
            else
                SetHiddenIfChanged(g3d.root, true)
            end
        else
            SetHiddenIfChanged(m.tex, true)
            SetHiddenIfChanged(g3d.root, true)
        end
    else
        if m then SetHiddenIfChanged(m.tex, true) end
        if g3d then SetHiddenIfChanged(g3d.root, true) end
    end

    local halfBeamH = (AeternalGroupTools.savedVars.alert.beamHeight or 60) * 0.5
    local anyGroupBeamDrawn = false
    for i = 1, MAX_GROUP_SLOTS do
        local b = AeternalGroupTools.beams3D[i]
        local d = AeternalGroupTools.slotData[i]
        if allowGroupBeams and d.active and not d.isPlayer and d.beamColorKey > 0 then
            -- Garde-fou instantané : empêche un rayon de vie basse de rester sur un allié venant de mourir
            if d.beamColorKey > 1 and IsUnitDead(d.unitTag) then
                d.isDead = true
                d.hp = 0
                d.hpPct = 0
                d.shield = 0
                d.trauma = 0
                RenderSingleSlot(i)
                if AeternalGroupTools.Session and AeternalGroupTools.Session.OnGroupMemberDied then
                    AeternalGroupTools.Session.OnGroupMemberDied(d.unitTag)
                end
            end

            if d.beamColorKey > 0 then
                UpdateSingleBeamPosition(b, d.unitTag, d.beamColorKey, heading, halfBeamH)
                anyGroupBeamDrawn = true
            else
                SetHiddenIfChanged(b.tex, true)
            end
        else
            SetHiddenIfChanged(b.tex, true)
        end
    end

    local tb = AeternalGroupTools.testBeam3D
    if tb then
        if testBeamKey > 0 then
            UpdateSingleBeamPosition(tb, "player", testBeamKey, heading, halfBeamH)
        else
            SetHiddenIfChanged(tb.tex, true)
        end
    end

    if not leaderTag and not anyGroupBeamDrawn and testBeamKey == 0 then
        Update3DLoopState()
    end
end

Update3DLoopState = function()
    local hudHidden = IsReticleHidden()
        or (SCENE_MANAGER and not SCENE_MANAGER:IsShowing("hud")
            and not SCENE_MANAGER:IsShowing("gamepad_hud")
            and not SCENE_MANAGER:IsShowing("gamepad_hud_scene"))

    local needLeader = (AeternalGroupTools.previewMarkerOnSelf or not hudHidden) and (GetLeaderMarkerTargetTag() ~= nil)
    local needGroupBeams = (not hudHidden) and HasAnyActiveGroupBeam()
    local needTestBeam = (TestBeamRoleToKey(AeternalGroupTools.testBeamRole) > 0)

    if needLeader or needGroupBeams or needTestBeam then
        UI.ApplyLeaderMarkerVisuals()
        UI.ApplyBeams3DVisuals()
        if not AeternalGroupTools.loop3DActive then
            AeternalGroupTools.loop3DActive = true
            EVENT_MANAGER:RegisterForUpdate(CFG.LOOP_3D_NAME, AeternalGroupTools.loop3DInterval, On3DUpdateTick)
        end
        On3DUpdateTick()
    else
        if AeternalGroupTools.loop3DActive then
            AeternalGroupTools.loop3DActive = false
            EVENT_MANAGER:UnregisterForUpdate(CFG.LOOP_3D_NAME)
        end
        if AeternalGroupTools.marker3D then SetHiddenIfChanged(AeternalGroupTools.marker3D.tex, true) end
        if AeternalGroupTools.ground3D then SetHiddenIfChanged(AeternalGroupTools.ground3D.root, true) end
        for i = 1, MAX_GROUP_SLOTS do
            if AeternalGroupTools.beams3D[i] then
                SetHiddenIfChanged(AeternalGroupTools.beams3D[i].tex, true)
            end
        end
        if AeternalGroupTools.testBeam3D then
            SetHiddenIfChanged(AeternalGroupTools.testBeam3D.tex, true)
        end
    end
end

-- ============================================================================
-- VISIBILITÉ GAMEPAD, BOUCLE DE MAINTENANCE ET BOUCLE DE PULSATION CRITIQUE
-- ============================================================================

local function ShouldHideGroupHUD()
    if AeternalGroupTools.previewMode then return false end
    local sv = AeternalGroupTools.savedVars
    if not sv then return true end
    if not IsAllowedByPvPSetting(sv.general.pvpOnly) then return true end
    if not IsUnitGrouped("player") then return true end
    return IsBaseHudSceneHidden()
end

local function OnAlertPulseTick()
    if ShouldHideGroupHUD() or not IsTextAlertEnabled() then
        RefreshAlertPulseLoopState()
        return
    end

    local alertCfg = AeternalGroupTools.savedVars.alert
    local alpha = GetDoublePulseAlpha(alertCfg.pulseSpeed or 120)
    local flashAlpha = alpha * 0.45
    local useFlash = (alertCfg.cardFlashEnabled == true)
    local anyActive = false

    for i = 1, MAX_GROUP_SLOTS do
        local d = AeternalGroupTools.slotData[i]
        local ui = AeternalGroupTools.slotsUI[i]
        if d.active and d.isCritical then
            anyActive = true
            SetHiddenIfChanged(ui.alertBorder.holder, false)
            ui.alertBorder.holder:SetAlpha(alpha)
            if useFlash then
                SetHiddenIfChanged(ui.alertFlash, false)
                ui.alertFlash:SetAlpha(flashAlpha)
            else
                SetHiddenIfChanged(ui.alertFlash, true)
            end
        else
            SetHiddenIfChanged(ui.alertBorder.holder, true)
            SetHiddenIfChanged(ui.alertFlash, true)
        end
    end

    if alertCfg.screenAlertEnabled and AeternalGroupTools.screenAlertsRoot then
        AeternalGroupTools.screenAlertsRoot:SetAlpha(0.55 + (alpha * 0.45))
    end

    if not anyActive then
        RefreshAlertPulseLoopState()
    end
end

RefreshAlertPulseLoopState = function()
    local shouldRun = false
    if not ShouldHideGroupHUD() and IsTextAlertEnabled() then
        for i = 1, MAX_GROUP_SLOTS do
            local d = AeternalGroupTools.slotData[i]
            if d.active and d.isCritical then
                shouldRun = true
                break
            end
        end
    end

    if shouldRun then
        if not AeternalGroupTools.pulseLoopActive then
            AeternalGroupTools.pulseLoopActive = true
            EVENT_MANAGER:RegisterForUpdate(CFG.PULSE_LOOP_NAME, AeternalGroupTools.pulseInterval, OnAlertPulseTick)
        end
    else
        if AeternalGroupTools.pulseLoopActive then
            AeternalGroupTools.pulseLoopActive = false
            EVENT_MANAGER:UnregisterForUpdate(CFG.PULSE_LOOP_NAME)
        end
        for i = 1, MAX_GROUP_SLOTS do
            local ui = AeternalGroupTools.slotsUI[i]
            if ui then
                SetHiddenIfChanged(ui.alertBorder.holder, true)
                SetHiddenIfChanged(ui.alertFlash, true)
            end
        end
        if AeternalGroupTools.screenAlertsRoot then
            AeternalGroupTools.screenAlertsRoot:SetAlpha(1)
        end
    end
end

local function OnMainMaintenanceTick()
    if ShouldHideGroupHUD() then
        RefreshVisibilityAndLoops()
        return
    end
    if AeternalGroupTools.previewMode then return end

    AeternalGroupTools.zoneCheckCounter = AeternalGroupTools.zoneCheckCounter + 1
    local checkZones = (AeternalGroupTools.zoneCheckCounter >= ZONE_CHECK_TICK_DIVISOR)
    local pZone = nil
    if checkZones then
        AeternalGroupTools.zoneCheckCounter = 0
        pZone = GetUnitZone("player") or ""
        AeternalGroupTools.playerZone = pZone
    end

    local anyDeathChange = false

    for i = 1, MAX_GROUP_SLOTS do
        local d = AeternalGroupTools.slotData[i]
        if d.active then
            local tag = d.unitTag
            if DoesUnitExist(tag) then
                local dirty = false

                -- Resynchro mort/vivant (rattrape tout événement perdu ou hors-ordre en gros lag Cyrodiil)
                local liveDead = IsUnitDead(tag)
                if d.isDead ~= liveDead then
                    d.isDead = liveDead
                    dirty = true
                    anyDeathChange = true
                    if liveDead then
                        d.hp = 0
                        d.hpPct = 0
                        d.shield = 0
                        d.trauma = 0
                        if AeternalGroupTools.Session and AeternalGroupTools.Session.OnGroupMemberDied then
                            AeternalGroupTools.Session.OnGroupMemberDied(tag)
                        end
                    else
                        d.rezState = 0
                        local curHp, maxHp, effHp = GetUnitPower(tag, MECHANIC_HEALTH)
                        local realMax = (effHp and effHp > 0) and effHp or ((maxHp and maxHp > 0) and maxHp or 1)
                        d.hp = curHp or 0
                        d.hpMax = realMax
                        d.hpPct = math_floor((d.hp / realMax) * 100)
                    end
                end

                if d.isDead then
                    local newRez = 0
                    if DoesUnitHaveResurrectPending(tag) then
                        newRez = 2
                    elseif IsUnitBeingResurrected(tag) then
                        newRez = 1
                    end
                    if d.rezState ~= newRez then
                        d.rezState = newRez
                        dirty = true
                    end
                end

                if checkZones then
                    local uZone = GetUnitZone(tag) or ""
                    local newSameZone = (pZone == "" or uZone == "" or uZone == pZone)
                    if d.sameZone ~= newSameZone then
                        d.sameZone = newSameZone
                        dirty = true
                    end
                end

                if dirty then
                    RenderSingleSlot(i)
                end
            end
        end
    end

    if anyDeathChange then
        RefreshScreenAlerts()
        Update3DLoopState()
    end
end

RefreshVisibilityAndLoops = function()
    local hideGroup = ShouldHideGroupHUD()
    local hideCombat = IsBaseHudSceneHidden()

    SetHiddenIfChanged(AeternalGroupTools.root, hideGroup)
    SetHiddenIfChanged(AeternalGroupTools.combatRoot, hideCombat)

    if not hideGroup then
        SetHiddenIfChanged(AeternalGroupTools.groupFrameRoot, not AeternalGroupTools.savedVars.groupFrame.enabled)
    end

    if hideGroup then
        if AeternalGroupTools.mainLoopActive then
            AeternalGroupTools.mainLoopActive = false
            EVENT_MANAGER:UnregisterForUpdate(CFG.MAIN_LOOP_NAME)
        end
    else
        if not AeternalGroupTools.mainLoopActive then
            AeternalGroupTools.mainLoopActive = true
            AeternalGroupTools.zoneCheckCounter = 0
            EVENT_MANAGER:RegisterForUpdate(CFG.MAIN_LOOP_NAME, AeternalGroupTools.mainInterval, OnMainMaintenanceTick)
        end
    end

    UI.ApplyBaseUnitFramesSuppression()
    RefreshCombatIndicator()
    RefreshScreenAlerts()
    RefreshAlertPulseLoopState()
    Update3DLoopState()

    if AeternalGroupTools.Session and AeternalGroupTools.Session.OnVisibilityChanged then
        AeternalGroupTools.Session.OnVisibilityChanged(hideCombat)
    end
end

-- ============================================================================
-- CALLBACKS ÉVÉNEMENTS (Natif, LibGroupCombatStats, LibGroupResources)
-- ============================================================================

function Events.OnHealthPowerUpdate(_, unitTag, _, powerType, powerValue, powerMax, powerEffectiveMax)
    if AeternalGroupTools.previewMode or powerType ~= MECHANIC_HEALTH then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    -- Protection anti-désynchro : un EVENT_POWER_UPDATE tardif (ex. HoT) ne doit jamais
    -- remettre un cadavre à vivant ni figer la barre de vie et le rayon de vie basse
    if IsUnitDead(unitTag) then
        local changed = (not d.isDead) or (d.hp ~= 0) or (d.hpPct ~= 0) or (d.shield ~= 0) or (d.trauma ~= 0)
        d.isDead = true
        d.hp = 0
        d.hpPct = 0
        d.shield = 0
        d.trauma = 0
        if changed then
            RenderSingleSlot(idx)
            RefreshScreenAlerts()
        end
        return
    end

    local realMax = (powerEffectiveMax and powerEffectiveMax > 0) and powerEffectiveMax or ((powerMax and powerMax > 0) and powerMax or 1)
    d.hp = powerValue or 0
    d.hpMax = realMax
    d.hpPct = math_floor((d.hp / realMax) * 100)
    if d.hp > 0 and d.isDead then
        d.isDead = false
        d.rezState = 0
    end
    RenderSingleSlot(idx)
end

function Events.OnPlayerResourcePowerUpdate(_, _, _, powerType, powerValue, powerMax, powerEffectiveMax)
    if AeternalGroupTools.previewMode then return end
    local pTag = AeternalGroupTools.playerGroupTag
    if not pTag then return end
    local idx = CACHE.tagToSlotIndex[pTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    local realMax = (powerEffectiveMax and powerEffectiveMax > 0) and powerEffectiveMax or ((powerMax and powerMax > 0) and powerMax or 1)
    local pct = (powerValue or 0) / realMax
    d.hasResourceData = true
    if powerType == MECHANIC_MAGICKA then
        d.magPct = pct
    elseif powerType == MECHANIC_STAMINA then
        d.stamPct = pct
    end
    RenderSingleSlot(idx)
end

function Events.OnPlayerUltimatePowerUpdate(_, _, _, powerType, powerValue)
    if AeternalGroupTools.previewMode or powerType ~= MECHANIC_ULTIMATE then return end
    local pTag = AeternalGroupTools.playerGroupTag
    if not pTag then return end
    local idx = CACHE.tagToSlotIndex[pTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active or not d.hasUltData then return end

    local clamped = math_max(0, math_min(500, powerValue or 0))
    if d.ultValue ~= clamped then
        d.ultValue = clamped
        RenderSingleSlot(idx)
        RefreshSummaryAndCustomTrackers()
    end
end

function Events.OnAttributeVisualAdded(_, unitTag, unitAttributeVisual, _, attributeType, _, value)
    if AeternalGroupTools.previewMode or attributeType ~= ATTRIBUTE_HEALTH then return end
    if unitAttributeVisual ~= ATTRIBUTE_VISUAL_POWER_SHIELDING and unitAttributeVisual ~= ATTRIBUTE_VISUAL_TRAUMA then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active or d.isDead then return end

    if unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
        d.shield = (value and value > 0) and value or 0
    else
        d.trauma = (value and value > 0) and value or 0
    end
    RenderSingleSlot(idx)
end

function Events.OnAttributeVisualUpdated(_, unitTag, unitAttributeVisual, _, attributeType, _, _, newValue)
    if AeternalGroupTools.previewMode or attributeType ~= ATTRIBUTE_HEALTH then return end
    if unitAttributeVisual ~= ATTRIBUTE_VISUAL_POWER_SHIELDING and unitAttributeVisual ~= ATTRIBUTE_VISUAL_TRAUMA then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active or d.isDead then return end

    if unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
        d.shield = (newValue and newValue > 0) and newValue or 0
    else
        d.trauma = (newValue and newValue > 0) and newValue or 0
    end
    RenderSingleSlot(idx)
end

function Events.OnAttributeVisualRemoved(_, unitTag, unitAttributeVisual, _, attributeType)
    if AeternalGroupTools.previewMode or attributeType ~= ATTRIBUTE_HEALTH then return end
    if unitAttributeVisual ~= ATTRIBUTE_VISUAL_POWER_SHIELDING and unitAttributeVisual ~= ATTRIBUTE_VISUAL_TRAUMA then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    if d.isDead then
        d.shield = 0
        d.trauma = 0
    elseif unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
        d.shield = QueryShieldForUnit(unitTag)
    else
        d.trauma = QueryTraumaForUnit(unitTag)
    end
    RenderSingleSlot(idx)
end

function Events.OnLGCSGroupUltUpdate(unitTag, data)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    ApplyUltDataToSlot(idx, data)
    RenderSingleSlot(idx)
    RefreshSummaryAndCustomTrackers()
end

function Events.OnLGCSPlayerUltUpdate(_, data)
    if AeternalGroupTools.previewMode or not IsUnitGrouped("player") then return end
    local groupIdx = GetGroupIndexByUnitTag("player")
    if not groupIdx then return end
    local playerTag = GetGroupUnitTagByIndex(groupIdx)
    if not playerTag then return end
    Events.OnLGCSGroupUltUpdate(playerTag, data)
end

function Events.OnGroupMagickaUpdate(unitTag, _, _, _, percent)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active or d.isPlayer then return end

    d.hasResourceData = true
    d.magPct = percent or 0
    RenderSingleSlot(idx)
end

function Events.OnGroupStaminaUpdate(unitTag, _, _, _, percent)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active or d.isPlayer then return end

    d.hasResourceData = true
    d.stamPct = percent or 0
    RenderSingleSlot(idx)
end

function Events.OnActiveWeaponPairChanged(_, activeWeaponPair)
    local isBack = (activeWeaponPair == WEAPON_PAIR_BACKUP)
    SendActiveBarState(false, isBack)

    if not AeternalGroupTools.previewMode and AeternalGroupTools.playerGroupTag then
        local idx = CACHE.tagToSlotIndex[AeternalGroupTools.playerGroupTag]
        if idx then
            local d = AeternalGroupTools.slotData[idx]
            if d and d.active then
                d.isBackbar = isBack
                d.hasBarSync = true
                RenderSingleSlot(idx)
                RefreshSummaryAndCustomTrackers()
            end
        end
    end
end

function Events.OnCombatStateChanged(_, inCombat)
    AeternalGroupTools.inCombat = (inCombat == true)
    RefreshCombatIndicator()
    if AeternalGroupTools.Inspect and AeternalGroupTools.Inspect.OnCombatStateChanged then
        AeternalGroupTools.Inspect.OnCombatStateChanged(AeternalGroupTools.inCombat)
    end
end

function Events.OnUnitDeathStateChanged(_, unitTag, isDead)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    local wasDead = d.isDead
    d.isDead = isDead
    if not isDead then
        d.rezState = 0
        local curHp, maxHp, effHp = GetUnitPower(unitTag, MECHANIC_HEALTH)
        local realMax = (effHp and effHp > 0) and effHp or ((maxHp and maxHp > 0) and maxHp or 1)
        d.hp = curHp or 0
        d.hpMax = realMax
        d.hpPct = math_floor((d.hp / realMax) * 100)
    else
        d.hp = 0
        d.hpPct = 0
        d.shield = 0
        d.trauma = 0
        -- Comptabilise 100% des morts du groupe (Explosion pestiférée, huile, chute, etc.) sans trafic réseau
        if not wasDead and AeternalGroupTools.Session and AeternalGroupTools.Session.OnGroupMemberDied then
            AeternalGroupTools.Session.OnGroupMemberDied(unitTag)
        end
    end
    RenderSingleSlot(idx)
    RefreshSummaryAndCustomTrackers()
    RefreshScreenAlerts()
    Update3DLoopState()
end

function Events.OnGroupConnectedStatus(_, unitTag, isOnline)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    d.isOnline = isOnline
    if not isOnline then
        d.hp = 0
        d.hpPct = 0
        d.shield = 0
        d.trauma = 0
        d.magPct = 0
        d.stamPct = 0
    end
    RenderSingleSlot(idx)
    RefreshSummaryAndCustomTrackers()
    RefreshScreenAlerts()
    Update3DLoopState()
end

function Events.OnGroupSupportRangeUpdate(_, unitTag, inRange)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    d.inRange = inRange
    RenderSingleSlot(idx)
end

function Events.OnGroupRoleChanged(_, unitTag, newRole)
    if AeternalGroupTools.previewMode then return end
    local idx = CACHE.tagToSlotIndex[unitTag]
    if not idx then return end
    local d = AeternalGroupTools.slotData[idx]
    if not d or not d.active then return end

    d.role = newRole or ROLE_NONE
    UpdateSlotPositions(false)
    RenderSingleSlot(idx)
    RefreshSummaryAndCustomTrackers()
    RefreshScreenAlerts()
end

function Events.OnLeaderUpdate(_, leaderTag)
    AeternalGroupTools.leaderUnitTag = leaderTag or GetGroupLeaderUnitTag()
    if AeternalGroupTools.previewMode then return end
    for i = 1, MAX_GROUP_SLOTS do
        local d = AeternalGroupTools.slotData[i]
        if d.active then
            d.isLeader = IsUnitGroupLeader(d.unitTag)
        end
    end
    UpdateSlotPositions(false)
    for i = 1, MAX_GROUP_SLOTS do
        if AeternalGroupTools.slotData[i].active then
            RenderSingleSlot(i)
        end
    end
    RefreshScreenAlerts()
    Update3DLoopState()
end

function Events.ExecuteDeferredRosterRefresh()
    AeternalGroupTools.rosterDebounceActive = false
    EVENT_MANAGER:UnregisterForUpdate(CFG.ROSTER_DEBOUNCE_NAME)
    RefreshGroupRoster()
    RefreshVisibilityAndLoops()
    if IsUnitGrouped("player") then
        SendActiveBarState(true)
    end
end

function Events.ScheduleRosterRefresh()
    if not AeternalGroupTools.rosterDebounceActive then
        AeternalGroupTools.rosterDebounceActive = true
        EVENT_MANAGER:RegisterForUpdate(CFG.ROSTER_DEBOUNCE_NAME, 50, Events.ExecuteDeferredRosterRefresh)
    end
end

function Events.OnGroupMemberLeft(_, characterName, _, isLocalPlayer)
    if isLocalPlayer then
        ZO_ClearTable(CACHE.memberBarStateByName)
    elseif characterName and characterName ~= "" then
        CACHE.memberBarStateByName[characterName] = nil
    end
    Events.ScheduleRosterRefresh()
end

function Events.OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING or newState == SCENE_SHOWN
        or newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        RefreshVisibilityAndLoops()
    end
end

function Events.HookHudScenes()
    if not SCENE_MANAGER then return end
    for i = 1, #CFG.HUD_SCENE_NAMES do
        local sceneName = CFG.HUD_SCENE_NAMES[i]
        if not AeternalGroupTools.hookedScenes[sceneName] then
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:RegisterCallback("StateChange", Events.OnSceneStateChange)
                AeternalGroupTools.hookedScenes[sceneName] = true
            end
        end
    end
end

function Events.OnPlayerActivated()
    AeternalGroupTools.inCombat = IsUnitInCombat("player")
    AeternalGroupTools.playerAlliance = GetUnitAlliance("player")
    Events.HookHudScenes()
    UI.ApplyBaseUnitFramesSuppression()
    RefreshGroupRoster()
    RefreshVisibilityAndLoops()
    Camp.Setup()
    Camp.RefreshState(nil)
    if IsUnitGrouped("player") then
        SendActiveBarState(true)
    end
    if AeternalGroupTools.Session and AeternalGroupTools.Session.OnPlayerActivated then
        AeternalGroupTools.Session.OnPlayerActivated()
    end
end

-- ============================================================================
-- MENU DE CONFIGURATION LIBADDONMENU-2.0 (Bilingue auto EN / FR)
-- ============================================================================

function UI.BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    AeternalGroupTools.lamPanel = LAM:RegisterAddonPanel("AeternalGroupToolsOptions", {
        type = "panel",
        name = "Aeternal Group Tools",
        displayName = "|cff5900Aeternal Group Tools|r",
        author = "|cff5900To|cb16754ud|c6374a8id|c1581fcef|r",
        version = AeternalGroupTools.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local sv = AeternalGroupTools.savedVars

    local customControls = {
        {
            type = "checkbox", name = T("Enable Custom Ultimate Trackers", "Activer le suivi d'ultimes personnalisés"),
            getFunc = function() return sv.customTrackers.enabled end,
            setFunc = function(v)
                sv.customTrackers.enabled = v
                UI.ApplyCustomTrackersVisuals()
                RefreshSummaryAndCustomTrackers()
            end,
        },
        {
            type = "slider", name = T("Position X", "Position X"), min = -1500, max = 1500, step = 5,
            getFunc = function() return sv.customTrackers.x end,
            setFunc = function(v) sv.customTrackers.x = v; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "slider", name = T("Position Y", "Position Y"), min = -1000, max = 1000, step = 5,
            getFunc = function() return sv.customTrackers.y end,
            setFunc = function(v) sv.customTrackers.y = v; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "dropdown", name = T("Layout", "Disposition"), choices = CFG.trackerLayoutMap.choices,
            getFunc = function() return CFG.trackerLayoutMap.toLabel[sv.customTrackers.layout] or CFG.trackerLayoutMap.choices[1] end,
            setFunc = function(lbl) sv.customTrackers.layout = CFG.trackerLayoutMap.toValue[lbl] or "Horizontal"; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "slider", name = T("Slot Width", "Largeur d'emplacement"), min = 80, max = 240, step = 2,
            getFunc = function() return sv.customTrackers.slotWidth end,
            setFunc = function(v) sv.customTrackers.slotWidth = v; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "slider", name = T("Slot Height", "Hauteur d'emplacement"), min = 24, max = 64, step = 2,
            getFunc = function() return sv.customTrackers.slotHeight end,
            setFunc = function(v) sv.customTrackers.slotHeight = v; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "slider", name = T("Slot Spacing", "Espacement entre emplacements"), min = 0, max = 24, step = 1,
            getFunc = function() return sv.customTrackers.spacing end,
            setFunc = function(v) sv.customTrackers.spacing = v; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "slider", name = T("Background Opacity", "Opacité du fond"), min = 0, max = 1, step = 0.1, decimals = 1,
            getFunc = function() return sv.customTrackers.bgOpacity end,
            setFunc = function(v)
                sv.customTrackers.bgOpacity = math_floor(v * 10 + 0.5) / 10
                UI.ApplyCustomTrackersVisuals()
            end,
        },
        {
            type = "dropdown", name = T("Border Position", "Position de la bordure"), choices = CFG.borderPosMap.choices,
            getFunc = function() return CFG.borderPosMap.toLabel[sv.customTrackers.borderPosition] or CFG.borderPosMap.choices[1] end,
            setFunc = function(lbl) sv.customTrackers.borderPosition = CFG.borderPosMap.toValue[lbl] or "Left"; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "colorpicker", name = T("Border Color", "Couleur de la bordure"),
            getFunc = function() return GetRGBA(sv.customTrackers.borderColor, 0.25, 0.80, 0.70, 1) end,
            setFunc = function(r, g, b, a)
                SetColorInPlace(sv.customTrackers, "borderColor", r, g, b, a)
                UI.ApplyCustomTrackersVisuals()
            end,
        },
        {
            type = "dropdown", name = T("Font Family", "Police"), choices = CFG.fontMap.choices,
            getFunc = function() return CFG.fontMap.toLabel[sv.customTrackers.font] or CFG.fontMap.choices[2] end,
            setFunc = function(lbl) sv.customTrackers.font = CFG.fontMap.toValue[lbl] or "Gamepad Bold"; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "dropdown", name = T("Font Style", "Style de police"), choices = CFG.styleMap.choices,
            getFunc = function() return CFG.styleMap.toLabel[sv.customTrackers.fontStyle] or CFG.styleMap.choices[1] end,
            setFunc = function(lbl) sv.customTrackers.fontStyle = CFG.styleMap.toValue[lbl] or "Outline"; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "slider", name = T("Font Size", "Taille de police"), min = 10, max = 32, step = 1,
            getFunc = function() return sv.customTrackers.fontSize end,
            setFunc = function(v) sv.customTrackers.fontSize = v; UI.ApplyCustomTrackersVisuals() end,
        },
        {
            type = "colorpicker", name = T("Default Text Color", "Couleur du texte par défaut"),
            getFunc = function() return GetRGBA(sv.customTrackers.textColor, 1, 1, 1, 1) end,
            setFunc = function(r, g, b, a)
                SetColorInPlace(sv.customTrackers, "textColor", r, g, b, a)
                UI.ApplyCustomTrackersVisuals()
                RefreshSummaryAndCustomTrackers()
            end,
        },
        {
            type = "colorpicker", name = T("Ready Text Color", "Couleur du texte (prêt)"),
            getFunc = function() return GetRGBA(sv.customTrackers.readyColor, 0.20, 0.95, 0.30, 1) end,
            setFunc = function(r, g, b, a)
                SetColorInPlace(sv.customTrackers, "readyColor", r, g, b, a)
                UI.ApplyCustomTrackersVisuals()
                RefreshSummaryAndCustomTrackers()
            end,
        },
    }

    for i = 1, MAX_CUSTOM_TRACKERS do
        customControls[#customControls + 1] = { type = "header", name = T("Tracker Slot ", "Emplacement ") .. i }
        customControls[#customControls + 1] = {
            type = "checkbox", name = T("Enable Slot ", "Activer l'emplacement ") .. i,
            getFunc = function() return sv.customTrackers.entries[i].enabled end,
            setFunc = function(v)
                sv.customTrackers.entries[i].enabled = v
                UI.ApplyCustomTrackersVisuals()
                RefreshSummaryAndCustomTrackers()
            end,
        }
        customControls[#customControls + 1] = {
            type = "editbox", name = T("Ability ID", "ID de compétence"),
            tooltip = T(
                "Enter the ESO Ability ID of the ultimate to track (base or morph ID).",
                "Saisissez l'ID de compétence ESO de l'ultime à suivre (ID de base ou d'évolution)."
            ),
            isMultiline = false,
            disabled = function() return not sv.customTrackers.entries[i].enabled end,
            getFunc = function() return tostring(sv.customTrackers.entries[i].abilityId or 0) end,
            setFunc = function(v)
                sv.customTrackers.entries[i].abilityId = tonumber(v) or 0
                UI.RebuildCustomTrackersMetadata()
                RefreshSummaryAndCustomTrackers()
            end,
        }
        customControls[#customControls + 1] = {
            type = "editbox", name = T("Display Name (Max 10 chars)", "Nom affiché (10 car. max)"),
            tooltip = T(
                "Custom short label shown on the tracker (automatically limited to 10 characters).",
                "Nom court affiché sur le suivi (automatiquement limité à 10 caractères)."
            ),
            isMultiline = false,
            disabled = function() return not sv.customTrackers.entries[i].enabled end,
            getFunc = function() return sv.customTrackers.entries[i].name or "" end,
            setFunc = function(v)
                sv.customTrackers.entries[i].name = TruncateName10(v)
                UI.RebuildCustomTrackersMetadata()
                RefreshSummaryAndCustomTrackers()
            end,
        }
    end

    local options = {
        {
            type = "checkbox",
            name = T(
                "|c00FF00Preview Mode (12-Player Test Group)|r",
                "|c00FF00Mode Aperçu (Groupe de test 12 joueurs)|r"
            ),
            tooltip = T(
                "Displays 12 dummy group members, alerts, counters, and the combat indicator to adjust your HUD while solo.",
                "Affiche 12 joueurs fictifs, les alertes, les compteurs et l'indicateur de combat pour régler votre HUD en solo."
            ),
            getFunc = function() return AeternalGroupTools.previewMode end,
            setFunc = function(v)
                AeternalGroupTools.previewMode = v
                RefreshGroupRoster()
                RefreshVisibilityAndLoops()
            end,
        },
        {
            type = "submenu",
            name = T("General Settings", "Paramètres généraux"),
            controls = {
                {
                    type = "checkbox", name = T("Hide Native Group Frames", "Masquer les cadres de groupe natifs"),
                    tooltip = T(
                        "Suppresses the default Gamepad group unit frames.",
                        "Masque les barres de groupe Gamepad par défaut du jeu."
                    ),
                    getFunc = function() return sv.general.hideBaseUnitFrames end,
                    setFunc = function(v)
                        sv.general.hideBaseUnitFrames = v
                        UI.ApplyBaseUnitFramesSuppression()
                    end,
                },
                {
                    type = "checkbox", name = T("PvP Zones Only (Cyrodiil / IC / BG)", "Zones JcJ uniquement (Cyrodiil / CI / CdB)"),
                    tooltip = T(
                        "Only displays the custom group HUD inside PvP zones.",
                        "N'affiche le HUD de groupe personnalisé que dans les zones JcJ."
                    ),
                    getFunc = function() return sv.general.pvpOnly end,
                    setFunc = function(v)
                        sv.general.pvpOnly = v
                        RefreshVisibilityAndLoops()
                    end,
                },
                {
                    type = "checkbox",
                    name = T("Forward Camp Radius Preview (Cyrodiil)", "Aperçu de la portée des camps (Cyrodiil)"),
                    tooltip = T(
                        "Shows the live respawn radius on the Cyrodiil map and minimap whenever a Forward Camp is in your active quickslot (requires LibMapPins-1.0).",
                        "Affiche en temps réel le cercle de portée de réanimation sur la carte et minimap de Cyrodiil tant qu'un camp avancé est dans votre emplacement rapide actif (nécessite LibMapPins-1.0)."
                    ),
                    disabled = function() return not AeternalGroupTools.campPinRegistered end,
                    getFunc = function() return sv.general.campPreviewEnabled ~= false end,
                    setFunc = function(v)
                        sv.general.campPreviewEnabled = v
                        Camp.RefreshState(nil)
                    end,
                },
                {
                    type = "slider", name = T("Out-of-Range Opacity", "Opacité hors de portée"), min = 0.1, max = 1.0, step = 0.05, decimals = 2,
                    getFunc = function() return sv.general.outOfRangeAlpha end,
                    setFunc = function(v) sv.general.outOfRangeAlpha = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Different Zone Opacity", "Opacité hors zone"), min = 0.1, max = 1.0, step = 0.05, decimals = 2,
                    getFunc = function() return sv.general.otherZoneAlpha end,
                    setFunc = function(v) sv.general.otherZoneAlpha = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Offline Opacity", "Opacité hors ligne"), min = 0.1, max = 1.0, step = 0.05, decimals = 2,
                    getFunc = function() return sv.general.offlineAlpha end,
                    setFunc = function(v) sv.general.offlineAlpha = v; RefreshAllSlotVisuals() end,
                },
            },
        },
        {
            type = "submenu",
            name = T("Group Frame Layout & Style", "Disposition et style du cadre de groupe"),
            controls = {
                {
                    type = "checkbox", name = T("Enable Group Frame", "Activer le cadre de groupe"),
                    getFunc = function() return sv.groupFrame.enabled end,
                    setFunc = function(v) sv.groupFrame.enabled = v; RefreshVisibilityAndLoops() end,
                },
                {
                    type = "dropdown", name = T("Group Layout", "Disposition du groupe"),
                    tooltip = T(
                        "Choose between two side-by-side columns (2x6) or a single vertical column placing players 7-12 below 1-6 (1x12).",
                        "Choisissez entre deux colonnes côte à côte (2x6) ou une seule colonne verticale plaçant les joueurs 7-12 sous 1-6 (1x12)."
                    ),
                    choices = CFG.groupLayoutMap.choices,
                    getFunc = function() return CFG.groupLayoutMap.toLabel[sv.groupFrame.layout or "2 Columns (2x6)"] or CFG.groupLayoutMap.choices[1] end,
                    setFunc = function(lbl) sv.groupFrame.layout = CFG.groupLayoutMap.toValue[lbl] or "2 Columns (2x6)"; UI.ApplyGroupFrameVisuals() end,
                },
                {
                    type = "checkbox", name = T("Auto-Sort Group (Leader -> Healer -> Shielder/Tank -> DD)", "Tri automatique (Chef -> Healer -> Shielder/Tank -> DD)"),
                    tooltip = T(
                        "Automatically places the Leader first, followed by Healers, Shielders/Tanks, and DDs without affecting unit tracking.",
                        "Place automatiquement le chef en premier, puis les Healer, les Shielder/Tank et les DD."
                    ),
                    getFunc = function() return sv.groupFrame.sortByRole end,
                    setFunc = function(v) sv.groupFrame.sortByRole = v; UpdateSlotPositions(true) end,
                },
                {
                    type = "slider", name = T("Position X", "Position X"), min = -1500, max = 1500, step = 5,
                    getFunc = function() return sv.groupFrame.x end,
                    setFunc = function(v) sv.groupFrame.x = v; UI.ApplyGroupFrameVisuals() end,
                },
                {
                    type = "slider", name = T("Position Y", "Position Y"), min = -1000, max = 1000, step = 5,
                    getFunc = function() return sv.groupFrame.y end,
                    setFunc = function(v) sv.groupFrame.y = v; UI.ApplyGroupFrameVisuals() end,
                },
                {
                    type = "slider", name = T("Card Width", "Largeur des cartes"), min = 150, max = 420, step = 2,
                    getFunc = function() return sv.groupFrame.cardWidth end,
                    setFunc = function(v) sv.groupFrame.cardWidth = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Card Height", "Hauteur des cartes"), min = 32, max = 90, step = 2,
                    tooltip = T(
                        "Increase Card Height if you want larger Name and Under-Name text without overlap.",
                        "Augmentez la hauteur des cartes pour agrandir le nom et la valeur en dessous sans chevauchement."
                    ),
                    getFunc = function() return sv.groupFrame.cardHeight end,
                    setFunc = function(v) sv.groupFrame.cardHeight = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Magicka / Stamina Bar Height", "Hauteur des barres Magie / Vigueur"), min = 4, max = 14, step = 1,
                    getFunc = function() return sv.groupFrame.resourceHeight end,
                    setFunc = function(v) sv.groupFrame.resourceHeight = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Group / Column Spacing", "Espacement groupes / colonnes"),
                    tooltip = T(
                        "Horizontal gap between columns in 2x6 layout, or vertical gap between players 1-6 and 7-12 in 1x12 layout.",
                        "Écart horizontal entre les colonnes en mode 2x6, ou écart vertical entre les joueurs 1-6 et 7-12 en mode 1x12."
                    ),
                    min = 0, max = 40, step = 1,
                    getFunc = function() return sv.groupFrame.colSpacing end,
                    setFunc = function(v) sv.groupFrame.colSpacing = v; UI.ApplyGroupFrameVisuals() end,
                },
                {
                    type = "slider", name = T("Row Spacing", "Espacement entre lignes"), min = 0, max = 30, step = 1,
                    getFunc = function() return sv.groupFrame.rowSpacing end,
                    setFunc = function(v) sv.groupFrame.rowSpacing = v; UI.ApplyGroupFrameVisuals() end,
                },
                {
                    type = "slider", name = T("Frame Background Opacity", "Opacité du fond des cartes"), min = 0, max = 1, step = 0.1, decimals = 1,
                    getFunc = function() return sv.groupFrame.bgOpacity end,
                    setFunc = function(v)
                        sv.groupFrame.bgOpacity = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyGroupFrameVisuals()
                    end,
                },
                {
                    type = "checkbox", name = T("Show Magicka & Stamina Bars", "Afficher les barres Magie & Vigueur"),
                    getFunc = function() return sv.groupFrame.showMagStam end,
                    setFunc = function(v) sv.groupFrame.showMagStam = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "checkbox", name = T("Show Class Icons", "Afficher les icônes de classe"),
                    tooltip = T(
                        "Displays a compact base class icon in the top-left corner of every player's health bar.",
                        "Affiche une petite icône de classe dans le coin haut gauche de la barre de vie de chaque joueur."
                    ),
                    getFunc = function() return sv.groupFrame.showClassIcon ~= false end,
                    setFunc = function(v) sv.groupFrame.showClassIcon = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "checkbox", name = T("Show Role Icons", "Afficher les icônes de rôle"),
                    tooltip = T(
                        "Displays a compact role icon in the bottom-left corner of every player's health bar.",
                        "Affiche une petite icône de rôle dans le coin bas gauche de la barre de vie de chaque joueur."
                    ),
                    getFunc = function() return sv.groupFrame.showRoleIcon end,
                    setFunc = function(v) sv.groupFrame.showRoleIcon = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "checkbox", name = T("Highlight Leader Frame", "Mettre en valeur le chef de groupe"),
                    getFunc = function() return sv.groupFrame.highlightLeader end,
                    setFunc = function(v) sv.groupFrame.highlightLeader = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "dropdown", name = T("Under-Name Value", "Valeur sous le nom"),
                    tooltip = T(
                        "Value displayed directly below the player's name on the left side of the health bar.",
                        "Valeur affichée directement sous le nom du joueur à gauche de la barre de vie."
                    ),
                    choices = CFG.infoValueMap.choices,
                    getFunc = function() return CFG.infoValueMap.toLabel[sv.groupFrame.infoUnderMode or "Health Percent"] or CFG.infoValueMap.choices[1] end,
                    setFunc = function(lbl)
                        sv.groupFrame.infoUnderMode = CFG.infoValueMap.toValue[lbl] or "Health Percent"
                        UI.ApplyGroupFrameVisuals()
                        RefreshAllSlotVisuals()
                    end,
                },
                {
                    type = "dropdown", name = T("Right Value", "Valeur à droite"),
                    tooltip = T(
                        "Large value centered vertically on the right side of the health bar.",
                        "Grande valeur centrée verticalement sur la droite de la barre de vie."
                    ),
                    choices = CFG.infoValueMap.choices,
                    getFunc = function() return CFG.infoValueMap.toLabel[sv.groupFrame.infoRightMode or "Ult Percent"] or CFG.infoValueMap.choices[3] end,
                    setFunc = function(lbl)
                        sv.groupFrame.infoRightMode = CFG.infoValueMap.toValue[lbl] or "Ult Percent"
                        UI.ApplyGroupFrameVisuals()
                        RefreshAllSlotVisuals()
                    end,
                },
                {
                    type = "dropdown", name = T("Font Family", "Police"), choices = CFG.fontMap.choices,
                    getFunc = function() return CFG.fontMap.toLabel[sv.groupFrame.font] or CFG.fontMap.choices[2] end,
                    setFunc = function(lbl) sv.groupFrame.font = CFG.fontMap.toValue[lbl] or "Gamepad Bold"; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "dropdown", name = T("Font Outline / Shadow Style", "Style de contour / ombre"), choices = CFG.styleMap.choices,
                    getFunc = function() return CFG.styleMap.toLabel[sv.groupFrame.fontStyle] or CFG.styleMap.choices[1] end,
                    setFunc = function(lbl) sv.groupFrame.fontStyle = CFG.styleMap.toValue[lbl] or "Outline"; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Name Font Size", "Taille du nom"), min = 10, max = 28, step = 1,
                    tooltip = T(
                        "Automatically capped to the available row height so it never overlaps the Under-Name value.",
                        "Limité automatiquement à la hauteur disponible pour ne jamais chevaucher la valeur sous le nom."
                    ),
                    getFunc = function() return sv.groupFrame.fontSize end,
                    setFunc = function(v) sv.groupFrame.fontSize = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Under-Name Value Font Size", "Taille de la valeur sous le nom"), min = 10, max = 26, step = 1,
                    tooltip = T(
                        "Automatically capped to the available row height so it never overlaps the player name.",
                        "Limité automatiquement à la hauteur disponible pour ne jamais chevaucher le nom."
                    ),
                    getFunc = function() return sv.groupFrame.underFontSize or 14 end,
                    setFunc = function(v) sv.groupFrame.underFontSize = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Right Value Font Size", "Taille de la valeur à droite"), min = 10, max = 32, step = 1,
                    tooltip = T(
                        "Font size of the right-side value centered across the full height of the health bar.",
                        "Taille de police de la valeur affichée à droite sur toute la hauteur de la barre de vie."
                    ),
                    getFunc = function() return sv.groupFrame.rightFontSize or 17 end,
                    setFunc = function(v) sv.groupFrame.rightFontSize = v; UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
            },
        },
        {
            type = "submenu",
            name = T("Colors (Bars & Overlays)", "Couleurs (Barres et textes)"),
            controls = {
                {
                    type = "colorpicker", name = T("Health Color (Charging Ultimate)", "Couleur de vie (ultime en charge)"),
                    getFunc = function() return GetRGBA(sv.colors.health, 0.85, 0.15, 0.15, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "health", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Health Color (Active Ultimate Ready)", "Couleur de vie (ultime actif prêt)"),
                    getFunc = function() return GetRGBA(sv.colors.ultReady, 0.15, 0.80, 0.25, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "ultReady", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Health Value Text Color", "Couleur du texte de vie"),
                    tooltip = T(
                        "Text color used whenever Health Percent or Health (Current / Max) is displayed.",
                        "Couleur utilisée lorsque le pourcentage de vie ou Vie (Actuelle / Max) est affiché."
                    ),
                    getFunc = function() return GetRGBA(sv.colors.healthText, 1.00, 0.28, 0.28, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "healthText", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Ultimate Value Text Color", "Couleur du texte d'ultime"),
                    tooltip = T(
                        "Text color used whenever Ult Percent or Ult Points is displayed.",
                        "Couleur utilisée lorsque le pourcentage ou les points d'ultime sont affichés."
                    ),
                    getFunc = function() return GetRGBA(sv.colors.ultText, 1.00, 1.00, 1.00, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "ultText", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Damage Shield Color", "Couleur du bouclier"),
                    getFunc = function() return GetRGBA(sv.colors.shield, 0.75, 0.25, 0.95, 0.75) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "shield", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Trauma Color", "Couleur du trauma"),
                    getFunc = function() return GetRGBA(sv.colors.trauma, 0.65, 0.78, 0.88, 0.80) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "trauma", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Magicka Bar Color", "Couleur de la barre de Magie"),
                    getFunc = function() return GetRGBA(sv.colors.magicka, 0.15, 0.45, 0.95, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "magicka", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Stamina Bar Color", "Couleur de la barre de Vigueur"),
                    getFunc = function() return GetRGBA(sv.colors.stamina, 0.15, 0.85, 0.25, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "stamina", r, g, b, a); UI.ApplyGroupFrameVisuals(); RefreshAllSlotVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Leader Highlight Color", "Couleur d'encadrement du chef"),
                    getFunc = function() return GetRGBA(sv.colors.leaderBorder, 1.0, 0.82, 0.15, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.colors, "leaderBorder", r, g, b, a); UI.ApplyGroupFrameVisuals() end,
                },
            },
        },
        {
            type = "submenu",
            name = T("Critical Health Role Alert", "Alertes de PV critiques par rôle"),
            controls = {
                {
                    type = "dropdown", name = T("Alert Mode", "Mode d'alerte"),
                    tooltip = T(
                        "Choose which critical health alerts are active: HUD/Screen Text + 3D Beams, 3D Beams only, Text only, or None.",
                        "Choisissez les alertes actives : Texte HUD/Écran + Rayons 3D, Rayons 3D seuls, Texte seul ou Aucun."
                    ),
                    choices = CFG.alertModeMap.choices,
                    getFunc = function() return CFG.alertModeMap.toLabel[sv.alert.mode or "Text + Beam"] or CFG.alertModeMap.choices[1] end,
                    setFunc = function(lbl)
                        sv.alert.mode = CFG.alertModeMap.toValue[lbl] or "Text + Beam"
                        RefreshAllSlotVisuals()
                    end,
                },
                {
                    type = "checkbox", name = T("Monitor Healer", "Surveiller les Healer"),
                    disabled = function() return GetAlertMode() == "None" end,
                    getFunc = function() return sv.alert.monitorHealer end,
                    setFunc = function(v) sv.alert.monitorHealer = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "checkbox", name = T("Monitor Tank / Shielder", "Surveiller les Tank / Shielder"),
                    disabled = function() return GetAlertMode() == "None" end,
                    getFunc = function() return sv.alert.monitorTank end,
                    setFunc = function(v) sv.alert.monitorTank = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "checkbox", name = T("Monitor DD", "Surveiller les DD"),
                    disabled = function() return GetAlertMode() == "None" end,
                    getFunc = function() return sv.alert.monitorDD end,
                    setFunc = function(v) sv.alert.monitorDD = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "checkbox", name = T("Monitor Group Leader", "Surveiller le chef de groupe"),
                    disabled = function() return GetAlertMode() == "None" end,
                    getFunc = function() return sv.alert.monitorLeader end,
                    setFunc = function(v) sv.alert.monitorLeader = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Shared Health Threshold (%)", "Seuil de PV partagé (%)"), min = 5, max = 85, step = 5,
                    tooltip = T(
                        "Shared threshold used for both HUD/Screen Text alerts and 3D Light Beams.",
                        "Seuil commun utilisé pour les alertes Texte et les rayons lumineux 3D."
                    ),
                    disabled = function() return GetAlertMode() == "None" end,
                    getFunc = function() return sv.alert.threshold end,
                    setFunc = function(v) sv.alert.threshold = v; RefreshAllSlotVisuals() end,
                },
                { type = "header", name = T("3D Light Beams (Low HP & Dead Teammates)", "Rayons lumineux 3D (PV bas et alliés morts)") },
                {
                    type = "checkbox", name = T("Cyrodiil / Imperial City Only", "Cyrodiil / Cité impériale uniquement"),
                    tooltip = T(
                        "Restricts 3D Light Beams to AvA PvP zones (auto-disabled in PvE dungeons/trials and Battlegrounds).",
                        "Limite les rayons 3D aux zones AvA JcJ (désactivé automatiquement en donjons/épreuves JcE et Champs de bataille)."
                    ),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return sv.alert.beamPvpOnly end,
                    setFunc = function(v) sv.alert.beamPvpOnly = v; Update3DLoopState() end,
                },
                {
                    type = "checkbox", name = T("Show Beam On Dead Teammates", "Afficher un rayon sur les alliés morts"),
                    tooltip = T(
                        "Displays a red light beam on dead group members to help spot revives in large fights (excludes yourself).",
                        "Affiche un rayon rouge sur les membres morts pour repérer les réanimations en plein combat (vous exclut)."
                    ),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return sv.alert.beamShowDead end,
                    setFunc = function(v) sv.alert.beamShowDead = v; RefreshAllSlotVisuals() end,
                },
                {
                    type = "slider", name = T("Beam Width", "Largeur du rayon"), min = 0.4, max = 6.0, step = 0.1, decimals = 1,
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return sv.alert.beamWidth end,
                    setFunc = function(v)
                        sv.alert.beamWidth = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "slider", name = T("Beam Height", "Hauteur du rayon"), min = 10, max = 120, step = 5,
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return sv.alert.beamHeight end,
                    setFunc = function(v) sv.alert.beamHeight = v; UI.ApplyBeams3DVisuals() end,
                },
                {
                    type = "slider", name = T("Beam Opacity", "Opacité du rayon"), min = 0.1, max = 1.0, step = 0.05, decimals = 2,
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return sv.alert.beamOpacity end,
                    setFunc = function(v)
                        sv.alert.beamOpacity = math_floor(v * 100 + 0.5) / 10
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "checkbox", name = T("Render Beam Through Walls", "Afficher le rayon à travers les murs"),
                    tooltip = T(
                        "Keeps light beams visible even behind keeps, walls, or terrain.",
                        "Garde les rayons visibles même derrière les forts, murs ou reliefs."
                    ),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return sv.alert.beamThroughWalls end,
                    setFunc = function(v) sv.alert.beamThroughWalls = v; UI.ApplyBeams3DVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Leader Beam Color (Priority)", "Couleur du rayon Chef (Prioritaire)"),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return GetRGBA(sv.alert.beamColors.leader, 0.72, 0.20, 1.00, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.alert.beamColors, "leader", r, g, b, a)
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = T("Healer Beam Color", "Couleur du rayon Healer"),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return GetRGBA(sv.alert.beamColors.healer, 1.00, 0.88, 0.15, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.alert.beamColors, "healer", r, g, b, a)
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = T("Tank / Shielder Beam Color", "Couleur du rayon Tank / Shielder"),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return GetRGBA(sv.alert.beamColors.tank, 0.15, 0.50, 1.00, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.alert.beamColors, "tank", r, g, b, a)
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = T("DD Beam Color", "Couleur du rayon DD"),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return GetRGBA(sv.alert.beamColors.dd, 1.00, 0.48, 0.08, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.alert.beamColors, "dd", r, g, b, a)
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = T("Dead Teammate Beam Color", "Couleur du rayon allié mort"),
                    disabled = function() return not IsBeamAlertEnabled() end,
                    getFunc = function() return GetRGBA(sv.alert.beamColors.dead, 1.00, 0.12, 0.12, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.alert.beamColors, "dead", r, g, b, a)
                        UI.ApplyBeams3DVisuals()
                    end,
                },
                {
                    type = "dropdown",
                    name = T("|c00FF00Test Beam On Self (Role / Dead)|r", "|c00FF00Tester le rayon sur soi (Rôle / Mort)|r"),
                    tooltip = T(
                        "Temporarily spawns the 3D light beam on your own character using the chosen role or Dead color to preview colors and size.",
                        "Affiche temporairement le rayon 3D sur votre personnage avec la couleur du rôle choisi ou Mort pour tester les réglages."
                    ),
                    choices = CFG.testBeamMap.choices,
                    getFunc = function() return CFG.testBeamMap.toLabel[AeternalGroupTools.testBeamRole] or CFG.testBeamMap.choices[1] end,
                    setFunc = function(lbl)
                        AeternalGroupTools.testBeamRole = CFG.testBeamMap.toValue[lbl] or "Off"
                        Update3DLoopState()
                    end,
                },
                { type = "header", name = T("HUD Card Pulse & Big Screen Text Alerts", "Pulsation des cartes et alertes texte à l'écran") },
                {
                    type = "slider", name = T("Pulse Speed (ms)", "Vitesse de pulsation (ms)"), min = 50, max = 300, step = 10,
                    disabled = function() return not IsTextAlertEnabled() end,
                    getFunc = function() return sv.alert.pulseSpeed end,
                    setFunc = function(v) sv.alert.pulseSpeed = v end,
                },
                {
                    type = "checkbox", name = T("Flash Translucent Card Overlay", "Flash translucide sur la carte"),
                    tooltip = T(
                        "Adds a pulsing translucent flash across the health bar (below text) for higher visibility.",
                        "Ajoute un flash translucide pulsant sur la barre de vie (sous le texte) pour une meilleure visibilité."
                    ),
                    disabled = function() return not IsTextAlertEnabled() end,
                    getFunc = function() return sv.alert.cardFlashEnabled end,
                    setFunc = function(v) sv.alert.cardFlashEnabled = v; RefreshAlertPulseLoopState() end,
                },
                {
                    type = "colorpicker", name = T("Card Alert Border & Flash Color", "Couleur de bordure et flash d'alerte"),
                    disabled = function() return not IsTextAlertEnabled() end,
                    getFunc = function() return GetRGBA(sv.alert.color, 1, 0.2, 0.2, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.alert, "color", r, g, b, a)
                        UI.ApplyGroupFrameVisuals()
                        UI.ApplyScreenAlertsVisuals()
                    end,
                },
                {
                    type = "checkbox", name = T("Enable Big Screen Text Alerts", "Activer les grandes alertes texte à l'écran"),
                    tooltip = T(
                        "Shows stacked banners (Healer Crit HP, Shielder/Tank Crit HP, DD Crit HP, Leader Crit HP) without overlapping.",
                        "Affiche des bannières empilées (Healer PV Crit, Shielder/Tank PV Crit, DD PV Crit, Chef PV Crit) sans superposition."
                    ),
                    disabled = function() return not IsTextAlertEnabled() end,
                    getFunc = function() return sv.alert.screenAlertEnabled end,
                    setFunc = function(v) sv.alert.screenAlertEnabled = v; RefreshScreenAlerts() end,
                },
                {
                    type = "slider", name = T("Screen Alert Position X", "Position X des alertes écran"), min = -1500, max = 1500, step = 5,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return sv.alert.screenX end,
                    setFunc = function(v) sv.alert.screenX = v; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "slider", name = T("Screen Alert Position Y", "Position Y des alertes écran"), min = -1000, max = 1000, step = 5,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return sv.alert.screenY end,
                    setFunc = function(v) sv.alert.screenY = v; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "slider", name = T("Vertical Stack Spacing", "Espacement vertical"), min = 0, max = 30, step = 1,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return sv.alert.screenSpacing end,
                    setFunc = function(v) sv.alert.screenSpacing = v; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "checkbox", name = T("Show Background Frame & Border", "Afficher le cadre et la bordure"),
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return sv.alert.screenShowFrame end,
                    setFunc = function(v) sv.alert.screenShowFrame = v; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "slider", name = T("Frame Background Opacity", "Opacité du fond du cadre"), min = 0, max = 1, step = 0.1, decimals = 1,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled or not sv.alert.screenShowFrame end,
                    getFunc = function() return sv.alert.screenBgOpacity end,
                    setFunc = function(v)
                        sv.alert.screenBgOpacity = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyScreenAlertsVisuals()
                        RefreshScreenAlerts()
                    end,
                },
                {
                    type = "dropdown", name = T("Frame Border Position", "Position de la bordure"), choices = CFG.borderPosMap.choices,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled or not sv.alert.screenShowFrame end,
                    getFunc = function() return CFG.borderPosMap.toLabel[sv.alert.screenBorderPosition] or CFG.borderPosMap.choices[3] end,
                    setFunc = function(lbl) sv.alert.screenBorderPosition = CFG.borderPosMap.toValue[lbl] or "Left & Right"; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "dropdown", name = T("Font Family", "Police"), choices = CFG.fontMap.choices,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return CFG.fontMap.toLabel[sv.alert.screenFont] or CFG.fontMap.choices[2] end,
                    setFunc = function(lbl) sv.alert.screenFont = CFG.fontMap.toValue[lbl] or "Gamepad Bold"; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "dropdown", name = T("Font Style", "Style de police"), choices = CFG.styleMap.choices,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return CFG.styleMap.toLabel[sv.alert.screenFontStyle] or CFG.styleMap.choices[1] end,
                    setFunc = function(lbl) sv.alert.screenFontStyle = CFG.styleMap.toValue[lbl] or "Outline"; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "slider", name = T("Font Size", "Taille de police"), min = 14, max = 48, step = 1,
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return sv.alert.screenFontSize end,
                    setFunc = function(v) sv.alert.screenFontSize = v; UI.ApplyScreenAlertsVisuals(); RefreshScreenAlerts() end,
                },
                {
                    type = "colorpicker", name = T("Screen Alert Text Color", "Couleur du texte d'alerte écran"),
                    disabled = function() return not IsTextAlertEnabled() or not sv.alert.screenAlertEnabled end,
                    getFunc = function() return GetRGBA(sv.alert.screenTextColor, 1, 0.22, 0.22, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.alert, "screenTextColor", r, g, b, a); UI.ApplyScreenAlertsVisuals() end,
                },
            },
        },
        {
            type = "submenu",
            name = T("Global Ultimates Ready Counter", "Compteur global d'ultimes prêts"),
            controls = {
                {
                    type = "checkbox", name = T("Enable Global Ult Counter", "Activer le compteur global d'ultimes"),
                    getFunc = function() return sv.ultSummary.enabled end,
                    setFunc = function(v) sv.ultSummary.enabled = v; RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "slider", name = T("Position X", "Position X"), min = -1500, max = 1500, step = 5,
                    getFunc = function() return sv.ultSummary.x end,
                    setFunc = function(v) sv.ultSummary.x = v; UI.ApplySummaryVisuals() end,
                },
                {
                    type = "slider", name = T("Position Y", "Position Y"), min = -1000, max = 1000, step = 5,
                    getFunc = function() return sv.ultSummary.y end,
                    setFunc = function(v) sv.ultSummary.y = v; UI.ApplySummaryVisuals() end,
                },
                {
                    type = "slider", name = T("Height", "Hauteur"), min = 22, max = 70, step = 2,
                    getFunc = function() return sv.ultSummary.height end,
                    setFunc = function(v) sv.ultSummary.height = v; UI.ApplySummaryVisuals() end,
                },
                {
                    type = "checkbox", name = T("Show DD Counter", "Afficher le compteur DD"),
                    getFunc = function() return sv.ultSummary.showDD end,
                    setFunc = function(v) sv.ultSummary.showDD = v; RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "checkbox", name = T("Show Healer Counter", "Afficher le compteur Healer"),
                    getFunc = function() return sv.ultSummary.showSupport end,
                    setFunc = function(v) sv.ultSummary.showSupport = v; RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "checkbox", name = T("Show Tank / Shielder Counter", "Afficher le compteur Tank / Shielder"),
                    getFunc = function() return sv.ultSummary.showTank end,
                    setFunc = function(v) sv.ultSummary.showTank = v; RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "dropdown", name = T("Tank Role Label", "Libellé du rôle Tank"), choices = CFG.tankLabelChoices,
                    tooltip = T(
                        "Also controls whether critical health screen alerts display 'Shielder Crit HP' or 'Tank Crit HP'.",
                        "Détermine également si l'alerte écran affiche « Shielder PV Crit » ou « Tank PV Crit »."
                    ),
                    getFunc = function() return sv.ultSummary.tankLabel end,
                    setFunc = function(v)
                        sv.ultSummary.tankLabel = v
                        RefreshSummaryAndCustomTrackers()
                        RefreshScreenAlerts()
                    end,
                },
                { type = "header", name = T("Push Ready Highlight (DD Only)", "Mise en valeur Push prêt (DD uniquement)") },
                {
                    type = "checkbox", name = T("Highlight When Push Ready", "Mettre en valeur quand le push est prêt"),
                    tooltip = T(
                        "Changes the counter text and border color once enough DD ultimates are ready.",
                        "Change la couleur du texte et de la bordure dès que suffisamment d'ultimes DD sont prêts."
                    ),
                    getFunc = function() return sv.ultSummary.pushReadyEnabled end,
                    setFunc = function(v) sv.ultSummary.pushReadyEnabled = v; UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "slider", name = T("Ready DD Ultimates Threshold", "Seuil d'ultimes DD prêts"), min = 1, max = 12, step = 1,
                    tooltip = T(
                        "Number of ready DD ultimates required to trigger the Push Ready highlight.",
                        "Nombre d'ultimes DD prêts requis pour activer la mise en valeur."
                    ),
                    disabled = function() return not sv.ultSummary.pushReadyEnabled end,
                    getFunc = function() return sv.ultSummary.pushReadyThreshold end,
                    setFunc = function(v) sv.ultSummary.pushReadyThreshold = v; UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "colorpicker", name = T("Push Ready Color", "Couleur Push prêt"),
                    disabled = function() return not sv.ultSummary.pushReadyEnabled end,
                    getFunc = function() return GetRGBA(sv.ultSummary.pushReadyColor, 0.20, 1.00, 0.30, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.ultSummary, "pushReadyColor", r, g, b, a)
                        UI.ApplySummaryVisuals()
                        RefreshSummaryAndCustomTrackers()
                    end,
                },
                { type = "header", name = T("Appearance", "Apparence") },
                {
                    type = "slider", name = T("Background Opacity", "Opacité du fond"), min = 0, max = 1, step = 0.1, decimals = 1,
                    getFunc = function() return sv.ultSummary.bgOpacity end,
                    setFunc = function(v)
                        sv.ultSummary.bgOpacity = math_floor(v * 10 + 0.5) / 10
                        UI.ApplySummaryVisuals()
                    end,
                },
                {
                    type = "dropdown", name = T("Border Position", "Position de la bordure"), choices = CFG.borderPosMap.choices,
                    getFunc = function() return CFG.borderPosMap.toLabel[sv.ultSummary.borderPosition] or CFG.borderPosMap.choices[1] end,
                    setFunc = function(lbl) sv.ultSummary.borderPosition = CFG.borderPosMap.toValue[lbl] or "Left"; UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "colorpicker", name = T("Border Color", "Couleur de la bordure"),
                    getFunc = function() return GetRGBA(sv.ultSummary.borderColor, 0.95, 0.80, 0.15, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.ultSummary, "borderColor", r, g, b, a); UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "dropdown", name = T("Font Family", "Police"), choices = CFG.fontMap.choices,
                    getFunc = function() return CFG.fontMap.toLabel[sv.ultSummary.font] or CFG.fontMap.choices[2] end,
                    setFunc = function(lbl) sv.ultSummary.font = CFG.fontMap.toValue[lbl] or "Gamepad Bold"; UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "dropdown", name = T("Font Style", "Style de police"), choices = CFG.styleMap.choices,
                    getFunc = function() return CFG.styleMap.toLabel[sv.ultSummary.fontStyle] or CFG.styleMap.choices[1] end,
                    setFunc = function(lbl) sv.ultSummary.fontStyle = CFG.styleMap.toValue[lbl] or "Outline"; UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "slider", name = T("Font Size", "Taille de police"), min = 10, max = 32, step = 1,
                    getFunc = function() return sv.ultSummary.fontSize end,
                    setFunc = function(v) sv.ultSummary.fontSize = v; UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
                {
                    type = "colorpicker", name = T("Font Color", "Couleur de police"),
                    getFunc = function() return GetRGBA(sv.ultSummary.textColor, 1, 1, 1, 1) end,
                    setFunc = function(r, g, b, a) SetColorInPlace(sv.ultSummary, "textColor", r, g, b, a); UI.ApplySummaryVisuals(); RefreshSummaryAndCustomTrackers() end,
                },
            },
        },
        {
            type = "submenu",
            name = T("Custom Ultimate Trackers (6 Slots)", "Suivi d'ultimes personnalisés (6 emplacements)"),
            controls = customControls,
        },
        {
            type = "submenu",
            name = T("Leader 3D Indicator (.dds)", "Indicateur 3D du chef de groupe (.dds)"),
            controls = {
                {
                    type = "checkbox", name = T("Enable Overhead 3D Leader Marker", "Activer le marqueur 3D au-dessus du chef"),
                    tooltip = T(
                        "Displays a 3D arrow above the group leader in open-world and PvP zones (auto-disabled in PvE dungeons/trials and Battlegrounds).",
                        "Affiche une flèche 3D au-dessus du chef de groupe en monde ouvert et JcJ (désactivé automatiquement en donjons/épreuves JcE et Champs de bataille)."
                    ),
                    getFunc = function() return sv.leaderMarker.enabled end,
                    setFunc = function(v) sv.leaderMarker.enabled = v; Update3DLoopState() end,
                },
                {
                    type = "checkbox", name = T("|c00FF00Test 3D Marker On Self|r", "|c00FF00Tester le marqueur 3D sur soi|r"),
                    tooltip = T(
                        "Temporarily displays the overhead arrow above yourself and the ground arrow pointing 12m North.",
                        "Affiche temporairement la flèche au-dessus de vous et la flèche au sol pointant à 12m vers le nord."
                    ),
                    getFunc = function() return AeternalGroupTools.previewMarkerOnSelf end,
                    setFunc = function(v) AeternalGroupTools.previewMarkerOnSelf = v; Update3DLoopState() end,
                },
                {
                    type = "checkbox", name = T("Cyrodiil / Imperial City Only", "Cyrodiil / Cité impériale uniquement"),
                    getFunc = function() return sv.leaderMarker.pvpOnly end,
                    setFunc = function(v) sv.leaderMarker.pvpOnly = v; Update3DLoopState() end,
                },
                {
                    type = "dropdown", name = T("Overhead Arrow Style", "Style de la flèche au-dessus"), choices = CFG.markerStyleMap.choices,
                    getFunc = function() return CFG.markerStyleMap.toLabel[sv.leaderMarker.style] or CFG.markerStyleMap.choices[2] end,
                    setFunc = function(lbl) sv.leaderMarker.style = CFG.markerStyleMap.toValue[lbl] or "Glow Arrow"; UI.ApplyLeaderMarkerVisuals() end,
                },
                {
                    type = "colorpicker", name = T("Arrows Color & Opacity", "Couleur et opacité des flèches"),
                    getFunc = function() return GetRGBA(sv.leaderMarker.color, 0, 1, 1, 0.85) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.leaderMarker, "color", r, g, b, a)
                        UI.ApplyLeaderMarkerVisuals()
                    end,
                },
                {
                    type = "slider", name = T("Overhead Arrow Scale", "Taille de la flèche au-dessus"), min = 0.2, max = 3.0, step = 0.1, decimals = 1,
                    getFunc = function() return sv.leaderMarker.scale end,
                    setFunc = function(v)
                        sv.leaderMarker.scale = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyLeaderMarkerVisuals()
                    end,
                },
                {
                    type = "slider", name = T("Vertical Height Offset", "Décalage vertical"), min = -3.0, max = 10.0, step = 0.1, decimals = 1,
                    getFunc = function() return sv.leaderMarker.verticalOffset end,
                    setFunc = function(v)
                        sv.leaderMarker.verticalOffset = math_floor(v * 10 + 0.5) / 10
                    end,
                },
                {
                    type = "checkbox", name = T("Render Overhead Arrow Through Walls", "Afficher la flèche à travers les murs"),
                    tooltip = T(
                        "Keeps the leader arrow visible even behind walls, siege, or players.",
                        "Garde la flèche du chef visible même derrière les murs, engins de siège ou joueurs."
                    ),
                    getFunc = function() return sv.leaderMarker.throughWalls end,
                    setFunc = function(v) sv.leaderMarker.throughWalls = v; UI.ApplyLeaderMarkerVisuals() end,
                },
                { type = "header", name = T("Ground Direction Arrow & Distance (3D)", "Flèche directionnelle au sol et distance (3D)") },
                {
                    type = "checkbox", name = T("Enable Ground Direction Arrow", "Activer la flèche directionnelle au sol"),
                    tooltip = T(
                        "Displays a flat rotating arrow around your character pointing toward the group leader.",
                        "Affiche une flèche au sol autour de votre personnage pointant vers le chef de groupe."
                    ),
                    getFunc = function() return sv.leaderMarker.groundArrowEnabled end,
                    setFunc = function(v) sv.leaderMarker.groundArrowEnabled = v; Update3DLoopState() end,
                },
                {
                    type = "dropdown", name = T("Ground Arrow Style", "Style de la flèche au sol"), choices = CFG.markerStyleMap.choices,
                    disabled = function() return not sv.leaderMarker.groundArrowEnabled end,
                    getFunc = function() return CFG.markerStyleMap.toLabel[sv.leaderMarker.groundStyle] or CFG.markerStyleMap.choices[2] end,
                    setFunc = function(lbl) sv.leaderMarker.groundStyle = CFG.markerStyleMap.toValue[lbl] or "Glow Arrow"; UI.ApplyLeaderMarkerVisuals() end,
                },
                {
                    type = "slider", name = T("Ground Arrow Scale", "Taille de la flèche au sol"), min = 0.2, max = 2.5, step = 0.1, decimals = 1,
                    disabled = function() return not sv.leaderMarker.groundArrowEnabled end,
                    getFunc = function() return sv.leaderMarker.groundScale end,
                    setFunc = function(v)
                        sv.leaderMarker.groundScale = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyLeaderMarkerVisuals()
                    end,
                },
                {
                    type = "slider", name = T("Ground Arrow Distance From Feet", "Distance de la flèche autour des pieds"), min = 0.6, max = 3.0, step = 0.1, decimals = 1,
                    disabled = function() return not sv.leaderMarker.groundArrowEnabled end,
                    getFunc = function() return sv.leaderMarker.groundRadius end,
                    setFunc = function(v)
                        sv.leaderMarker.groundRadius = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyLeaderMarkerVisuals()
                    end,
                },
                {
                    type = "checkbox", name = T("Hide Ground Arrow When Close", "Masquer la flèche au sol à proximité"),
                    tooltip = T(
                        "Automatically hides the ground arrow when you are already stacked close to the leader.",
                        "Masque automatiquement la flèche au sol lorsque vous êtes déjà proche du chef."
                    ),
                    disabled = function() return not sv.leaderMarker.groundArrowEnabled end,
                    getFunc = function() return sv.leaderMarker.hideGroundWhenClose end,
                    setFunc = function(v) sv.leaderMarker.hideGroundWhenClose = v end,
                },
                {
                    type = "slider", name = T("Hide Ground Arrow Distance", "Distance de masquage de la flèche"), min = 1, max = 15, step = 1,
                    disabled = function() return not sv.leaderMarker.groundArrowEnabled or not sv.leaderMarker.hideGroundWhenClose end,
                    getFunc = function() return sv.leaderMarker.hideGroundDistance end,
                    setFunc = function(v) sv.leaderMarker.hideGroundDistance = v end,
                },
                {
                    type = "checkbox", name = T("Show Distance Under Feet", "Afficher la distance sous les pieds"),
                    tooltip = T(
                        "Displays the distance in meters to the group leader beneath your character's feet.",
                        "Affiche la distance jusqu'au chef de groupe sous les pieds de votre personnage."
                    ),
                    getFunc = function() return sv.leaderMarker.showDistanceText end,
                    setFunc = function(v) sv.leaderMarker.showDistanceText = v; Update3DLoopState() end,
                },
                {
                    type = "checkbox", name = T("Dynamic Distance Color (Green / Yellow / Red)", "Couleur dynamique de distance (Vert / Jaune / Rouge)"),
                    tooltip = T(
                        "Green < 15m (on crown), Yellow 15-28m (edge of support range), Red > 28m (off crown).",
                        "Vert < 15m (sur le chef), Jaune 15-28m (limite de portée soins), Rouge > 28m (trop loin)."
                    ),
                    disabled = function() return not sv.leaderMarker.showDistanceText end,
                    getFunc = function() return sv.leaderMarker.distanceDynamicColor end,
                    setFunc = function(v) sv.leaderMarker.distanceDynamicColor = v; UI.ApplyLeaderMarkerVisuals() end,
                },
            },
        },
        {
            type = "submenu",
            name = T("Combat State Indicator", "Indicateur d'état de combat"),
            controls = {
                {
                    type = "checkbox", name = T("Enable Combat Indicator", "Activer l'indicateur de combat"),
                    getFunc = function() return sv.combatIndicator.enabled end,
                    setFunc = function(v) sv.combatIndicator.enabled = v; RefreshCombatIndicator() end,
                },
                {
                    type = "checkbox", name = T("Only Show In Combat", "Afficher uniquement en combat"),
                    tooltip = T(
                        "Hides the 'Not in Combat' label outside of combat.",
                        "Masque le texte « Hors combat » en dehors des combats."
                    ),
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return sv.combatIndicator.onlyInCombat end,
                    setFunc = function(v) sv.combatIndicator.onlyInCombat = v; RefreshCombatIndicator() end,
                },
                {
                    type = "slider", name = T("Position X", "Position X"), min = -1500, max = 1500, step = 5,
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return sv.combatIndicator.x end,
                    setFunc = function(v) sv.combatIndicator.x = v; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
                {
                    type = "slider", name = T("Position Y", "Position Y"), min = -1000, max = 1000, step = 5,
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return sv.combatIndicator.y end,
                    setFunc = function(v) sv.combatIndicator.y = v; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
                {
                    type = "colorpicker", name = T("In Combat Color", "Couleur « En combat »"),
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return GetRGBA(sv.combatIndicator.inCombatColor, 1, 0.2, 0.2, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.combatIndicator, "inCombatColor", r, g, b, a)
                        UI.ApplyCombatIndicatorVisuals()
                        RefreshCombatIndicator()
                    end,
                },
                {
                    type = "colorpicker", name = T("Not in Combat Color", "Couleur « Hors combat »"),
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return GetRGBA(sv.combatIndicator.outOfCombatColor, 0.2, 0.95, 0.25, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.combatIndicator, "outOfCombatColor", r, g, b, a)
                        UI.ApplyCombatIndicatorVisuals()
                        RefreshCombatIndicator()
                    end,
                },
                {
                    type = "checkbox", name = T("Show Background Frame & Border", "Afficher le cadre et la bordure"),
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return sv.combatIndicator.showFrame end,
                    setFunc = function(v) sv.combatIndicator.showFrame = v; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
                {
                    type = "slider", name = T("Background Opacity", "Opacité du fond"), min = 0, max = 1, step = 0.1, decimals = 1,
                    disabled = function() return not sv.combatIndicator.enabled or not sv.combatIndicator.showFrame end,
                    getFunc = function() return sv.combatIndicator.bgOpacity end,
                    setFunc = function(v)
                        sv.combatIndicator.bgOpacity = math_floor(v * 10 + 0.5) / 10
                        UI.ApplyCombatIndicatorVisuals()
                        RefreshCombatIndicator()
                    end,
                },
                {
                    type = "dropdown", name = T("Border Position", "Position de la bordure"), choices = CFG.borderPosMap.choices,
                    disabled = function() return not sv.combatIndicator.enabled or not sv.combatIndicator.showFrame end,
                    getFunc = function() return CFG.borderPosMap.toLabel[sv.combatIndicator.borderPosition] or CFG.borderPosMap.choices[1] end,
                    setFunc = function(lbl) sv.combatIndicator.borderPosition = CFG.borderPosMap.toValue[lbl] or "Left"; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
                {
                    type = "dropdown", name = T("Font Family", "Police"), choices = CFG.fontMap.choices,
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return CFG.fontMap.toLabel[sv.combatIndicator.font] or CFG.fontMap.choices[2] end,
                    setFunc = function(lbl) sv.combatIndicator.font = CFG.fontMap.toValue[lbl] or "Gamepad Bold"; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
                {
                    type = "dropdown", name = T("Font Style", "Style de police"), choices = CFG.styleMap.choices,
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return CFG.styleMap.toLabel[sv.combatIndicator.fontStyle] or CFG.styleMap.choices[1] end,
                    setFunc = function(lbl) sv.combatIndicator.fontStyle = CFG.styleMap.toValue[lbl] or "Outline"; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
                {
                    type = "slider", name = T("Font Size", "Taille de police"), min = 12, max = 42, step = 1,
                    disabled = function() return not sv.combatIndicator.enabled end,
                    getFunc = function() return sv.combatIndicator.fontSize end,
                    setFunc = function(v) sv.combatIndicator.fontSize = v; UI.ApplyCombatIndicatorVisuals(); RefreshCombatIndicator() end,
                },
            },
        },
    }

    -- Submenu Inspecteur de build (uniquement pour les Lead / CoLead d'Æternal, juste au-dessus du suivi de sortie)
    if AeternalGroupTools.Inspect and AeternalGroupTools.Inspect.BuildLAMSubmenu then
        local inspectSub = AeternalGroupTools.Inspect.BuildLAMSubmenu()
        if inspectSub then
            options[#options + 1] = inspectSub
        end
    end

    -- Submenu du suivi de sortie placé tout en bas du menu LAM2
    if AeternalGroupTools.Session and AeternalGroupTools.Session.BuildLAMSubmenu then
        options[#options + 1] = AeternalGroupTools.Session.BuildLAMSubmenu()
    end

    LAM:RegisterOptionControls("AeternalGroupToolsOptions", options)
end

-- ============================================================================
-- INITIALISATION ET ENREGISTREMENT DES ÉVÉNEMENTS
-- ============================================================================

function Events.OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- Version 3 conservée pour ne pas écraser tes réglages existants
    AeternalGroupTools.savedVars = ZO_SavedVars:NewAccountWide("AeternalGroupToolsSV", 3, nil, defaults)
    AeternalGroupTools.inCombat = IsUnitInCombat("player")
    AeternalGroupTools.playerAlliance = GetUnitAlliance("player")

    UI.BuildZeroCostUltFallbackMap()
    UI.InitSlotDataPool()

    local wm = WINDOW_MANAGER
    AeternalGroupTools.root = wm:CreateTopLevelWindow(ADDON_NAME .. "Root")
    AeternalGroupTools.root:SetAnchorFill()
    AeternalGroupTools.root:SetMouseEnabled(false)
    AeternalGroupTools.root:SetMovable(false)
    AeternalGroupTools.root:SetDrawTier(DT_HIGH)

    AeternalGroupTools.combatRoot = wm:CreateTopLevelWindow(ADDON_NAME .. "CombatRoot")
    AeternalGroupTools.combatRoot:SetAnchorFill()
    AeternalGroupTools.combatRoot:SetMouseEnabled(false)
    AeternalGroupTools.combatRoot:SetMovable(false)
    AeternalGroupTools.combatRoot:SetDrawTier(DT_HIGH)

    AeternalGroupTools.groupFrameRoot = wm:CreateControl(ADDON_NAME .. "GroupFrameRoot", AeternalGroupTools.root, CT_CONTROL)
    for i = 1, MAX_GROUP_SLOTS do
        AeternalGroupTools.slotsUI[i] = UI.CreateGroupSlotControl(i)
    end

    AeternalGroupTools.summaryUI = UI.CreateUltSummaryControl()
    AeternalGroupTools.customRootUI = UI.CreateCustomTrackersControl()
    UI.CreateScreenAlertsControls()
    AeternalGroupTools.combatUI = UI.CreateCombatIndicatorControl()
    UI.CreateAll3DControls()

    UI.ApplyGroupFrameVisuals()
    UI.ApplySummaryVisuals()
    UI.ApplyCustomTrackersVisuals()
    UI.ApplyScreenAlertsVisuals()
    UI.ApplyCombatIndicatorVisuals()
    UI.ApplyLeaderMarkerVisuals()
    UI.ApplyBeams3DVisuals()

    if LibGroupCombatStats and LibGroupCombatStats.RegisterAddon then
        AeternalGroupTools.lgcs = LibGroupCombatStats.RegisterAddon(ADDON_NAME, { "ULT" })
        if AeternalGroupTools.lgcs then
            AeternalGroupTools.lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_ULT_UPDATE, Events.OnLGCSGroupUltUpdate)
            AeternalGroupTools.lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_PLAYER_ULT_UPDATE, Events.OnLGCSPlayerUltUpdate)
        end
    end

    if LibGroupBroadcast and LibGroupBroadcast.GetHandlerApi then
        local gr = LibGroupBroadcast:GetHandlerApi("GroupResources")
        if gr then
            AeternalGroupTools.groupResources = gr
            gr:RegisterForMagickaChanges(Events.OnGroupMagickaUpdate)
            gr:RegisterForStaminaChanges(Events.OnGroupStaminaUpdate)
        end
    end

    -- Partage des utilitaires communs avec les modules Session & Inspect
    AeternalGroupTools.Shared = {
        T = T,
        CFG = CFG,
        UI = UI,
        GetRGBA = GetRGBA,
        SetColorInPlace = SetColorInPlace,
        SetHiddenIfChanged = SetHiddenIfChanged,
        BuildFontString = BuildFontString,
        IsBaseHudSceneHidden = IsBaseHudSceneHidden,
    }

    Events.SetupActiveBarProtocol()
    if AeternalGroupTools.Session and AeternalGroupTools.Session.Init then
        AeternalGroupTools.Session.Init()
    end
    if AeternalGroupTools.Inspect and AeternalGroupTools.Inspect.Init then
        AeternalGroupTools.Inspect.Init()
    end

    Camp.Setup()
    Events.HookHudScenes()
    UI.ApplyBaseUnitFramesSuppression()
    UI.BuildSettingsMenu()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, Events.OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, Events.OnActiveWeaponPairChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_COMBAT_STATE, Events.OnCombatStateChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTIVE_QUICKSLOT_CHANGED, Camp.OnActiveQuickslotChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CampSlots", EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, Camp.OnHotbarsUpdated)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_HP", EVENT_POWER_UPDATE, Events.OnHealthPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_HP", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_HP", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, MECHANIC_HEALTH)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerMag", EVENT_POWER_UPDATE, Events.OnPlayerResourcePowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_PlayerMag", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_PlayerMag", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, MECHANIC_MAGICKA)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerStam", EVENT_POWER_UPDATE, Events.OnPlayerResourcePowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_PlayerStam", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_PlayerStam", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, MECHANIC_STAMINA)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerUlt", EVENT_POWER_UPDATE, Events.OnPlayerUltimatePowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_PlayerUlt", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_PlayerUlt", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, MECHANIC_ULTIMATE)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_VisAdd", EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, Events.OnAttributeVisualAdded)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_VisAdd", EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_VisUpd", EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, Events.OnAttributeVisualUpdated)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_VisUpd", EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_VisRem", EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, Events.OnAttributeVisualRemoved)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_VisRem", EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_UCreate", EVENT_UNIT_CREATED, Events.ScheduleRosterRefresh)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_UCreate", EVENT_UNIT_CREATED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_UDestroy", EVENT_UNIT_DESTROYED, Events.ScheduleRosterRefresh)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_UDestroy", EVENT_UNIT_DESTROYED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_JOINED, Events.ScheduleRosterRefresh)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_LEFT, Events.OnGroupMemberLeft)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_UPDATE, Events.ScheduleRosterRefresh)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_LEADER_UPDATE, Events.OnLeaderUpdate)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Dead", EVENT_UNIT_DEATH_STATE_CHANGED, Events.OnUnitDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Dead", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_CONNECTED_STATUS, Events.OnGroupConnectedStatus)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_SUPPORT_RANGE_UPDATE, Events.OnGroupSupportRangeUpdate)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, Events.OnGroupRoleChanged)

    if EVENT_RETICLE_HIDDEN_UPDATE then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RETICLE_HIDDEN_UPDATE, RefreshVisibilityAndLoops)
    end

    RefreshGroupRoster()
    RefreshVisibilityAndLoops()
    Camp.RefreshState(nil)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, Events.OnAddOnLoaded)