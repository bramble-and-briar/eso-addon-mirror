-- ============================================================================
-- TruePvPAlert
-- Addon d'alertes PvP prioritaires en temps réel (Console / Gamepad uniquement)
-- Optimisé pour zéro allocation Lua en combat et filtrage natif côté C++
-- ============================================================================

local ADDON_NAME = "TruePvPAlert"
local ALERT_LOOP_NAME = "TruePvPAlertLoop"

local TruePvPAlert = {
    name = ADDON_NAME,
    version = "1.0",
    updateInterval = 50,            -- Rafraîchissement des timers & flash (20 Hz, actif uniquement pendant une alerte)
    soundCooldownMs = 250,          -- Anti-doublon sonore si CombatEvent + EffectChanged arrivent ensemble
    previewMode = false,
    previewSample = "CC Dodge",
    alertLoopActive = false,
    inPvPContext = false,
    hookedScenes = {},
    registeredListeners = {},       -- Suivi des événements filtrés actuellement actifs

    -- État des alertes actives (pré-alloué, zéro recréation de table en combat)
    ccActive = false,
    ccEndTimeMs = 0,
    ccLastSoundMs = 0,

    corrosiveActive = false,
    corrosiveEndTimeMs = 0,
    corrosiveLastSoundMs = 0,
    activeCorrosiveSources = {},    -- Table réutilisée sur place (clés mises à nil à expiration)

    onslaughtActive = false,
    onslaughtEndTimeMs = 0,
    onslaughtLastSoundMs = 0,

    -- Cache de rendu pour éviter tout appel UI / SetText / SetColor inutile
    renderedAlertKey = nil,
    renderedCorrosiveCount = -1,
    renderedTimerTenths = -1,
    renderedFlashApplied = false,
}

-- Raccourcis locaux pour éviter les recherches globales dans les boucles rapides
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_abs = math.abs
local math_sin = math.sin
local string_format = string.format
local pairs = pairs
local type = type

local GetFrameTimeMilliseconds = GetFrameTimeMilliseconds
local GetFrameTimeSeconds = GetFrameTimeSeconds
local GetNumBuffs = GetNumBuffs
local GetUnitBuffInfo = GetUnitBuffInfo
local IsUnitInCombat = IsUnitInCombat
local IsUnitDead = IsUnitDead
local IsReticleHidden = IsReticleHidden
local IsPlayerInAvAWorld = IsPlayerInAvAWorld
local IsActiveWorldBattleground = IsActiveWorldBattleground
local IsInImperialCity = IsInImperialCity
local GetDuelInfo = GetDuelInfo
local PlaySound = PlaySound

local BORDER_SIZE = 3
local TITLE_BOTTOM_GAP = 1
local TIMER_AREA_WIDTH = 72

-- Durées des alertes (en millisecondes)
local CC_DODGE_DURATION_MS = 1000
local CORROSIVE_DURATION_MS = 3000
local ONSLAUGHT_DURATION_MS = 8000

-- ============================================================================
-- TABLE DES SORTS SUIVIS (Extensible facilement pour de futurs Ability IDs)
-- ============================================================================
-- kind : "cc" | "corrosive" | "onslaught"
-- listenEffect : écoute aussi EVENT_EFFECT_CHANGED sur "player" pour ne rater aucun debuff

local ABILITY_DEFINITIONS = {
    -- Priorité 1 : DK CC (Petrify / Fossilize / Shattering Rocks)
    { abilityId = 259138, alertKey = "ccDodge",   kind = "cc",        listenEffect = true  }, -- Petrify (debuff)
    { abilityId = 54931,  alertKey = "ccDodge",   kind = "cc",        listenEffect = true  }, -- Fossilize (debuff)
    { abilityId = 32685,  alertKey = "ccDodge",   kind = "cc",        listenEffect = true  }, -- Fossilize
    { abilityId = 32678,  alertKey = "ccDodge",   kind = "cc",        listenEffect = true  }, -- Shattering Rocks

    -- Priorité 2 : DK Corrosive Armor
    { abilityId = 17879,  alertKey = "corrosive", kind = "corrosive", listenEffect = false }, -- Corrosive Armor (DoT tick)

    -- Priorité 3 : 2H Ultimate Assaut / Onslaught
    { abilityId = 83229,  alertKey = "onslaught", kind = "onslaught", listenEffect = false }, -- Onslaught
}

-- Index rapide O(1) par abilityId + noms d'événements pré-construits (zéro allocation plus tard)
local ABILITY_BY_ID = {}
for i = 1, #ABILITY_DEFINITIONS do
    local def = ABILITY_DEFINITIONS[i]
    def.combatEventName = string_format("%s_Cbt_%d", ADDON_NAME, def.abilityId)
    def.effectEventName = string_format("%s_Eff_%d", ADDON_NAME, def.abilityId)
    ABILITY_BY_ID[def.abilityId] = def
end

-- Résultats de dégâts acceptés pour Corrosive Armor & Onslaught (coups bloqués et boucliers inclus)
local VALID_DAMAGE_RESULTS = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED] = true,
}

-- Résultats explicitement ignorés pour le CC Dodge (évite les faux positifs sur esquive/immunité/fin)
local IGNORED_CC_RESULTS = {
    [ACTION_RESULT_IMMUNE] = true,
    [ACTION_RESULT_DODGED] = true,
    [ACTION_RESULT_REFLECTED] = true,
    [ACTION_RESULT_MISS] = true,
    [ACTION_RESULT_RESIST] = true,
    [ACTION_RESULT_EFFECT_FADED] = true,
    [ACTION_RESULT_FAILED] = true,
}

-- Pré-allocation des chaînes de compte à rebours (0.0s -> 15.0s) : zéro string.format en combat
local MAX_PREBUILT_TENTHS = 150
local TIMER_STRINGS = {}
for t = 0, MAX_PREBUILT_TENTHS do
    TIMER_STRINGS[t] = string_format("%.1fs", t / 10)
end

-- Pré-allocation des textes Corrosive multi-sources (x1 -> x12)
local CORROSIVE_STACK_TEXTS = {
    [1] = "CORROSIVE ARMOR",
}
for n = 2, 12 do
    CORROSIVE_STACK_TEXTS[n] = string_format("CORROSIVE ARMOR x%d", n)
end

-- Scènes Gamepad / HUD surveillées pour la visibilité
local HUD_SCENE_NAMES = {
    "gamepad_hud_scene",
    "gamepad_hud",
    "hud",
    "battleground_scoreboard",
}

-- Mapping des polices Gamepad & Natives (identique à TrueStatsDisplayer)
local fontMapping = {
    ["Gamepad Medium"]   = "$(GAMEPAD_MEDIUM_FONT)",
    ["Gamepad Bold"]     = "$(GAMEPAD_BOLD_FONT)",
    ["Medium (Default)"] = "$(MEDIUM_FONT)",
    ["Bold"]             = "$(BOLD_FONT)",
    ["Antique"]          = "$(ANTIQUE_FONT)",
    ["Stone Tablet"]     = "$(STONE_TABLET_FONT)",
    ["Chat Font"]        = "$(CHAT_FONT)",
}

local fontChoices = {
    "Gamepad Medium", "Gamepad Bold", "Medium (Default)", "Bold", "Antique", "Stone Tablet", "Chat Font",
}

local styleMapping = {
    ["Outline"]           = "outline",
    ["Thick Soft Shadow"] = "soft-shadow-thick",
    ["Thin Soft Shadow"]  = "soft-shadow-thin",
    ["Drop Shadow"]       = "shadow",
    ["None"]              = "",
}
local availableStyleChoices = { "Outline", "Thick Soft Shadow", "Thin Soft Shadow", "Drop Shadow", "None" }

local borderPositionChoices = { "Left", "Right", "Left & Right", "Bottom", "Top", "Bottom & Top", "Hidden" }
local previewSampleChoices = { "CC Dodge", "Corrosive Armor", "Corrosive Armor x2", "Onslaught" }

-- Sons natifs ESO vérifiés
local soundMapping = {
    ["None"]               = nil,
    ["Duel Start"]         = SOUNDS.DUEL_START,
    ["Alert Error"]        = SOUNDS.GENERAL_ALERT_ERROR,
    ["Notification"]       = SOUNDS.NEW_NOTIFICATION,
    ["Ability Failed"]     = SOUNDS.ABILITY_FAILED,
    ["Champion Committed"] = SOUNDS.CHAMPION_POINTS_COMMITTED,
    ["Champion Respec"]    = SOUNDS.CHAMPION_RESPEC_ACCEPT,
}
local soundChoices = {
    "None", "Duel Start", "Alert Error", "Notification", "Ability Failed", "Champion Committed", "Champion Respec",
}

-- Valeurs par défaut sauvegardées
local defaults = {
    general = {
        enabled = true,
        pvpOnly = true,
        combatOnly = false,
        hideWhenDead = true,
        masterSound = true,
    },
    box = {
        x = 0,
        y = -210,
        width = 360,
        height = 58,
        showOuterFrame = true,
        bgOpacity = 0.9,
        borderPosition = "Left & Right",
        showTitle = true,
        showTimer = true,
        font = "Gamepad Bold",
        fontStyle = "Outline",
        fontSize = 24,
        timerFontSize = 22,
    },
    alerts = {
        ccDodge = {
            enabled = "Yes",
            titleText = "CC WARNING",
            alertText = "ROLL NOW",
            borderColor = { r = 1.00, g = 0.85, b = 0.15, a = 1 },
            textColor = { r = 1.00, g = 0.95, b = 0.25, a = 1 },
            flashEnabled = true,
            sound = "Duel Start",
        },
        corrosive = {
            enabled = "Yes",
            titleText = "DK ULTIMATE",
            alertText = "CORROSIVE ARMOR",
            borderColor = { r = 0.95, g = 0.20, b = 0.20, a = 1 },
            textColor = { r = 1.00, g = 0.30, b = 0.30, a = 1 },
            flashEnabled = false,
            sound = "Duel Start",
        },
        onslaught = {
            enabled = "Yes",
            titleText = "2H ULTIMATE",
            alertText = "ONSLAUGHT",
            borderColor = { r = 0.95, g = 0.50, b = 0.15, a = 1 },
            textColor = { r = 1.00, g = 0.65, b = 0.25, a = 1 },
            flashEnabled = false,
            sound = "Duel Start",
        },
    },
}

-- Déclarations anticipées
local OnAlertLoopTick
local RefreshVisibilityAndLoop
local SyncEventListeners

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

local function BuildFontString(fontName, size, styleName)
    local fontPath = fontMapping[fontName] or "$(GAMEPAD_BOLD_FONT)"
    local outline = styleMapping[styleName] or "outline"
    if outline ~= "" then
        return string_format("%s|%d|%s", fontPath, size, outline)
    end
    return string_format("%s|%d", fontPath, size)
end

local function ClearTableInPlace(tbl)
    for k in pairs(tbl) do
        tbl[k] = nil
    end
end

-- Vérifie si le joueur est en zone PvP (Cyrodiil, Cité Impériale, Battleground) ou en duel
local function ComputePvPContext()
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then
        return true
    end
    if IsInImperialCity and IsInImperialCity() then
        return true
    end
    if GetDuelInfo then
        local duelState = GetDuelInfo()
        if duelState == DUEL_STATE_DUELING or duelState == DUEL_STATE_DUEL_PENDING then
            return true
        end
    end
    return false
end

-- Vérifie uniquement l'immunité au stun (ne pas confondre avec l'immunité immobilisation)
local function IsPlayerStunImmune()
    local nowSec = GetFrameTimeSeconds()
    local numBuffs = GetNumBuffs("player")
    for buffIndex = 1, numBuffs do
        local _, _, timeEnding, _, _, _, _, _, abilityType, statusEffectType = GetUnitBuffInfo("player", buffIndex)
        if abilityType == ABILITY_TYPE_IMMUNITY
            and statusEffectType == STATUS_EFFECT_TYPE_STUN
            and (timeEnding == 0 or timeEnding > nowSec) then
            return true
        end
    end
    return false
end

local function PlayAlertSound(alertKey, nowMs)
    local gen = TruePvPAlert.savedVars.general
    if not gen.masterSound then return end

    local alertCfg = TruePvPAlert.savedVars.alerts[alertKey]
    if not alertCfg then return end

    local soundId = soundMapping[alertCfg.sound]
    if not soundId then return end

    -- Anti-doublon sonore par alerte (utile si CombatEvent + EffectChanged arrivent simultanément)
    if alertKey == "ccDodge" then
        if (nowMs - TruePvPAlert.ccLastSoundMs) < TruePvPAlert.soundCooldownMs then return end
        TruePvPAlert.ccLastSoundMs = nowMs
    elseif alertKey == "corrosive" then
        if (nowMs - TruePvPAlert.corrosiveLastSoundMs) < TruePvPAlert.soundCooldownMs then return end
        TruePvPAlert.corrosiveLastSoundMs = nowMs
    elseif alertKey == "onslaught" then
        if (nowMs - TruePvPAlert.onslaughtLastSoundMs) < TruePvPAlert.soundCooldownMs then return end
        TruePvPAlert.onslaughtLastSoundMs = nowMs
    end

    PlaySound(soundId)
end

-- ============================================================================
-- CRÉATION ET STYLISATION DE LA BOÎTE D'ALERTE (Pré-allouée au chargement)
-- ============================================================================

local function CreateAlertUI()
    local wm = WINDOW_MANAGER

    local root = wm:CreateTopLevelWindow(ADDON_NAME .. "Root")
    root:SetAnchorFill()
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    root:SetDrawTier(DT_HIGH)
    root:SetHidden(true)

    local container = wm:CreateControl(ADDON_NAME .. "Container", root, CT_CONTROL)

    -- Cadre noir extérieur de 3 px toujours opaque en 4 segments (désactivable via showOuterFrame)
    local outerTop = wm:CreateControl(ADDON_NAME .. "OuterTop", container, CT_TEXTURE)
    outerTop:SetAnchor(TOPLEFT, container, TOPLEFT, -BORDER_SIZE, -BORDER_SIZE)
    outerTop:SetAnchor(BOTTOMRIGHT, container, TOPRIGHT, BORDER_SIZE, 0)
    outerTop:SetColor(0, 0, 0, 1)
    outerTop:SetDrawTier(DT_LOW)

    local outerBottom = wm:CreateControl(ADDON_NAME .. "OuterBottom", container, CT_TEXTURE)
    outerBottom:SetAnchor(TOPLEFT, container, BOTTOMLEFT, -BORDER_SIZE, 0)
    outerBottom:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, BORDER_SIZE, BORDER_SIZE)
    outerBottom:SetColor(0, 0, 0, 1)
    outerBottom:SetDrawTier(DT_LOW)

    local outerLeft = wm:CreateControl(ADDON_NAME .. "OuterLeft", container, CT_TEXTURE)
    outerLeft:SetAnchor(TOPLEFT, container, TOPLEFT, -BORDER_SIZE, 0)
    outerLeft:SetAnchor(BOTTOMRIGHT, container, BOTTOMLEFT, 0, 0)
    outerLeft:SetColor(0, 0, 0, 1)
    outerLeft:SetDrawTier(DT_LOW)

    local outerRight = wm:CreateControl(ADDON_NAME .. "OuterRight", container, CT_TEXTURE)
    outerRight:SetAnchor(TOPLEFT, container, TOPRIGHT, 0, 0)
    outerRight:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, BORDER_SIZE, 0)
    outerRight:SetColor(0, 0, 0, 1)
    outerRight:SetDrawTier(DT_LOW)

    local bg = wm:CreateControl(ADDON_NAME .. "BG", container, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetDrawTier(DT_LOW)

    -- Deux textures de bordure colorée pour supporter les paires (Left & Right / Bottom & Top)
    local borderBarA = wm:CreateControl(ADDON_NAME .. "BorderBarA", container, CT_TEXTURE)
    borderBarA:SetDrawTier(DT_MEDIUM)

    local borderBarB = wm:CreateControl(ADDON_NAME .. "BorderBarB", container, CT_TEXTURE)
    borderBarB:SetDrawTier(DT_MEDIUM)

    local titleLabel = wm:CreateControl(ADDON_NAME .. "Title", container, CT_LABEL)
    titleLabel:SetDrawLayer(DL_OVERLAY)
    titleLabel:SetDrawTier(DT_HIGH)
    titleLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    local contentArea = wm:CreateControl(ADDON_NAME .. "Content", container, CT_CONTROL)
    contentArea:SetDrawTier(DT_HIGH)

    local mainLabel = wm:CreateControl(ADDON_NAME .. "MainLabel", contentArea, CT_LABEL)
    mainLabel:SetDrawLayer(DL_OVERLAY)
    mainLabel:SetDrawTier(DT_HIGH)
    mainLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    mainLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local timerLabel = wm:CreateControl(ADDON_NAME .. "TimerLabel", contentArea, CT_LABEL)
    timerLabel:SetDrawLayer(DL_OVERLAY)
    timerLabel:SetDrawTier(DT_HIGH)
    timerLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    timerLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    TruePvPAlert.root = root
    TruePvPAlert.ui = {
        container = container,
        outerTop = outerTop,
        outerBottom = outerBottom,
        outerLeft = outerLeft,
        outerRight = outerRight,
        bg = bg,
        borderBarA = borderBarA,
        borderBarB = borderBarB,
        titleLabel = titleLabel,
        contentArea = contentArea,
        mainLabel = mainLabel,
        timerLabel = timerLabel,
    }
end

local function InvalidateRenderCache()
    TruePvPAlert.renderedAlertKey = nil
    TruePvPAlert.renderedCorrosiveCount = -1
    TruePvPAlert.renderedTimerTenths = -1
    TruePvPAlert.renderedFlashApplied = false
end

local function ApplyBoxLayout()
    local ui = TruePvPAlert.ui
    local box = TruePvPAlert.savedVars.box
    if not ui or not box then return end

    -- Cadre noir extérieur optionnel
    local hideOuter = not box.showOuterFrame
    SetHiddenIfChanged(ui.outerTop, hideOuter)
    SetHiddenIfChanged(ui.outerBottom, hideOuter)
    SetHiddenIfChanged(ui.outerLeft, hideOuter)
    SetHiddenIfChanged(ui.outerRight, hideOuter)

    -- Opacité du fond intérieur
    local bgOpacity = (box.bgOpacity ~= nil) and box.bgOpacity or 0.9
    ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
    SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

    -- Position de la bordure d'accentuation colorée
    ui.borderBarA:ClearAnchors()
    ui.borderBarB:ClearAnchors()

    local borderPos = box.borderPosition or "Left & Right"
    local padL, padR, padT, padB = 4, 4, 1, 1

    if borderPos == "Hidden" then
        SetHiddenIfChanged(ui.borderBarA, true)
        SetHiddenIfChanged(ui.borderBarB, true)
    elseif borderPos == "Left" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetWidth(3)
        padL = 7
    elseif borderPos == "Right" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarA:SetWidth(3)
        padR = 7
    elseif borderPos == "Left & Right" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, false)
        ui.borderBarA:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetWidth(3)
        ui.borderBarB:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarB:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarB:SetWidth(3)
        padL = 7
        padR = 7
    elseif borderPos == "Bottom" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarA:SetHeight(3)
        padB = 4
    elseif borderPos == "Top" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarA:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarA:SetHeight(3)
        padT = 4
    elseif borderPos == "Bottom & Top" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, false)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarA:SetHeight(3)
        ui.borderBarB:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarB:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarB:SetHeight(3)
        padB = 4
        padT = 4
    end

    ui.container:ClearAnchors()
    ui.container:SetAnchor(CENTER, GuiRoot, CENTER, box.x, box.y)
    ui.container:SetDimensions(box.width, box.height)

    -- Polices du titre, du texte principal et du compte à rebours
    local mainFontSize = box.fontSize or 24
    local timerFontSize = box.timerFontSize or 22
    local titleFontSize = math_max(10, mainFontSize - 9)
    local titleH = titleFontSize + 2

    ui.titleLabel:SetFont(BuildFontString(box.font, titleFontSize, box.fontStyle))
    ui.mainLabel:SetFont(BuildFontString(box.font, mainFontSize, box.fontStyle))
    ui.timerLabel:SetFont(BuildFontString(box.font, timerFontSize, box.fontStyle))

    -- Zone de contenu (avec ou sans titre supérieur)
    ui.contentArea:ClearAnchors()
    if box.showTitle then
        SetHiddenIfChanged(ui.titleLabel, false)
        ui.titleLabel:ClearAnchors()
        ui.titleLabel:SetAnchor(TOPLEFT, ui.container, TOPLEFT, padL, padT)
        ui.titleLabel:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, -padR, padT)
        ui.titleLabel:SetHeight(titleH)
        ui.contentArea:SetAnchor(TOPLEFT, ui.titleLabel, BOTTOMLEFT, 0, TITLE_BOTTOM_GAP)
        ui.contentArea:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, -padR, -padB)
    else
        SetHiddenIfChanged(ui.titleLabel, true)
        ui.contentArea:SetAnchor(TOPLEFT, ui.container, TOPLEFT, padL, padT)
        ui.contentArea:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, -padR, -padB)
    end

    -- Ancrage du label principal et du timer (séparés pour éviter tout tremblement du texte)
    ui.mainLabel:ClearAnchors()
    ui.timerLabel:ClearAnchors()
    if box.showTimer then
        local timerW = math_max(54, math_floor(timerFontSize * 2.8))
        if timerW > (box.width * 0.4) then
            timerW = TIMER_AREA_WIDTH
        end
        SetHiddenIfChanged(ui.timerLabel, false)
        ui.timerLabel:SetAnchor(TOPRIGHT, ui.contentArea, TOPRIGHT, -2, 0)
        ui.timerLabel:SetAnchor(BOTTOMRIGHT, ui.contentArea, BOTTOMRIGHT, -2, 0)
        ui.timerLabel:SetWidth(timerW)

        ui.mainLabel:SetAnchor(TOPLEFT, ui.contentArea, TOPLEFT, 2, 0)
        ui.mainLabel:SetAnchor(BOTTOMRIGHT, ui.timerLabel, BOTTOMLEFT, -4, 0)
    else
        SetHiddenIfChanged(ui.timerLabel, true)
        ui.mainLabel:SetAnchorFill(ui.contentArea)
    end

    InvalidateRenderCache()
end

-- ============================================================================
-- GESTION DES ALERTES ACTIVES, PRIORITÉ ET RENDU OPTIMISÉ
-- ============================================================================

local function ClearAllActiveAlerts()
    TruePvPAlert.ccActive = false
    TruePvPAlert.ccEndTimeMs = 0

    TruePvPAlert.corrosiveActive = false
    TruePvPAlert.corrosiveEndTimeMs = 0
    ClearTableInPlace(TruePvPAlert.activeCorrosiveSources)

    TruePvPAlert.onslaughtActive = false
    TruePvPAlert.onslaughtEndTimeMs = 0

    InvalidateRenderCache()
end

-- Compte les sources actives de Corrosive Armor et purge les expirées sur place
local function RefreshAndCountCorrosiveSources(nowMs)
    local sources = TruePvPAlert.activeCorrosiveSources
    local count = 0
    for sourceKey, expireAt in pairs(sources) do
        if expireAt <= nowMs then
            sources[sourceKey] = nil
        else
            count = count + 1
        end
    end
    return count
end

-- Purge les alertes expirées et retourne l'état actif courant
local function PruneExpiredAlerts(nowMs)
    if TruePvPAlert.ccActive then
        if nowMs >= TruePvPAlert.ccEndTimeMs or IsPlayerStunImmune() then
            TruePvPAlert.ccActive = false
            TruePvPAlert.ccEndTimeMs = 0
        end
    end

    local corrosiveCount = 0
    if TruePvPAlert.corrosiveActive then
        corrosiveCount = RefreshAndCountCorrosiveSources(nowMs)
        if corrosiveCount <= 0 or nowMs >= TruePvPAlert.corrosiveEndTimeMs then
            TruePvPAlert.corrosiveActive = false
            TruePvPAlert.corrosiveEndTimeMs = 0
            ClearTableInPlace(TruePvPAlert.activeCorrosiveSources)
            corrosiveCount = 0
        end
    end

    if TruePvPAlert.onslaughtActive and nowMs >= TruePvPAlert.onslaughtEndTimeMs then
        TruePvPAlert.onslaughtActive = false
        TruePvPAlert.onslaughtEndTimeMs = 0
    end

    return corrosiveCount
end

local function ShouldHideUIForContext()
    if TruePvPAlert.previewMode then return false end

    local gen = TruePvPAlert.savedVars.general
    if not gen.enabled then return true end
    if gen.pvpOnly and not TruePvPAlert.inPvPContext then return true end
    if gen.hideWhenDead and IsUnitDead("player") then return true end
    if gen.combatOnly and not IsUnitInCombat("player") then return true end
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

local function StopAlertLoop()
    if TruePvPAlert.alertLoopActive then
        TruePvPAlert.alertLoopActive = false
        EVENT_MANAGER:UnregisterForUpdate(ALERT_LOOP_NAME)
    end
end

local function EnsureAlertLoopRunning()
    if not TruePvPAlert.alertLoopActive then
        TruePvPAlert.alertLoopActive = true
        EVENT_MANAGER:RegisterForUpdate(ALERT_LOOP_NAME, TruePvPAlert.updateInterval, OnAlertLoopTick)
    end
end

-- Détermine l'alerte prioritaire à afficher (Option B : boîte unique prioritaire)
local function RenderAlertState(nowMs)
    local ui = TruePvPAlert.ui
    if not ui then return false end

    local alertKey = nil
    local remainingMs = 0
    local corrosiveCount = 0

    if TruePvPAlert.previewMode then
        local sample = TruePvPAlert.previewSample
        if sample == "Corrosive Armor" then
            alertKey = "corrosive"
            corrosiveCount = 1
            remainingMs = 2400
        elseif sample == "Corrosive Armor x2" then
            alertKey = "corrosive"
            corrosiveCount = 2
            remainingMs = 2400
        elseif sample == "Onslaught" then
            alertKey = "onslaught"
            remainingMs = 6800
        else
            alertKey = "ccDodge"
            remainingMs = 800
        end
    else
        corrosiveCount = PruneExpiredAlerts(nowMs)

        -- Priorité 1 : CC Dodge (Fossilize / Petrify / Shattering Rocks)
        if TruePvPAlert.ccActive then
            alertKey = "ccDodge"
            remainingMs = TruePvPAlert.ccEndTimeMs - nowMs
        -- Priorité 2 : Corrosive Armor
        elseif corrosiveCount > 0 then
            alertKey = "corrosive"
            remainingMs = TruePvPAlert.corrosiveEndTimeMs - nowMs
        -- Priorité 3 : Onslaught (Assaut)
        elseif TruePvPAlert.onslaughtActive then
            alertKey = "onslaught"
            remainingMs = TruePvPAlert.onslaughtEndTimeMs - nowMs
        end
    end

    if not alertKey then
        SetHiddenIfChanged(TruePvPAlert.root, true)
        TruePvPAlert.renderedAlertKey = nil
        TruePvPAlert.renderedCorrosiveCount = -1
        TruePvPAlert.renderedTimerTenths = -1
        return false
    end

    SetHiddenIfChanged(TruePvPAlert.root, false)

    local box = TruePvPAlert.savedVars.box
    local alertCfg = TruePvPAlert.savedVars.alerts[alertKey]
    local br, bg, bb, ba = GetRGBA(alertCfg.borderColor, 1, 1, 1, 1)
    local tr, tg, tb, ta = GetRGBA(alertCfg.textColor, 1, 1, 1, 1)

    -- Mise à jour des couleurs et titres uniquement lors d'un changement d'alerte prioritaire
    if TruePvPAlert.renderedAlertKey ~= alertKey then
        TruePvPAlert.renderedAlertKey = alertKey
        TruePvPAlert.renderedCorrosiveCount = -1
        TruePvPAlert.renderedTimerTenths = -1

        ui.borderBarA:SetColor(br, bg, bb, ba)
        ui.borderBarB:SetColor(br, bg, bb, ba)
        ui.titleLabel:SetColor(br, bg, bb, 0.95)
        ui.titleLabel:SetText(alertCfg.titleText or "")
        ui.mainLabel:SetColor(tr, tg, tb, ta)
        ui.timerLabel:SetColor(tr, tg, tb, ta)
        TruePvPAlert.renderedFlashApplied = false

        if alertKey ~= "corrosive" then
            ui.mainLabel:SetText(alertCfg.alertText or "")
        end
    end

    -- Texte Corrosive Armor (mis à jour uniquement si le nombre de DKs change)
    if alertKey == "corrosive" and TruePvPAlert.renderedCorrosiveCount ~= corrosiveCount then
        TruePvPAlert.renderedCorrosiveCount = corrosiveCount
        local clampedCount = math_min(12, math_max(1, corrosiveCount))
        ui.mainLabel:SetText(CORROSIVE_STACK_TEXTS[clampedCount])
    end

    -- Compte à rebours ultra-léger (lookup pré-alloué, zéro string.format en combat)
    if box.showTimer then
        local tenths = math_floor((math_max(0, remainingMs) + 99) / 100)
        if tenths > MAX_PREBUILT_TENTHS then tenths = MAX_PREBUILT_TENTHS end
        if TruePvPAlert.renderedTimerTenths ~= tenths then
            TruePvPAlert.renderedTimerTenths = tenths
            ui.timerLabel:SetText(TIMER_STRINGS[tenths])
        end
    end

    -- Effet flash optionnel (onde douce sur la bordure, ou sur le texte si bordure masquée)
    if alertCfg.flashEnabled then
        local pulse = 0.25 + (0.75 * math_abs(math_sin(nowMs * 0.012)))
        if (box.borderPosition or "Left & Right") == "Hidden" then
            ui.mainLabel:SetColor(tr, tg, tb, ta * pulse)
        else
            ui.borderBarA:SetColor(br, bg, bb, ba * pulse)
            ui.borderBarB:SetColor(br, bg, bb, ba * pulse)
        end
        TruePvPAlert.renderedFlashApplied = true
    elseif TruePvPAlert.renderedFlashApplied then
        ui.borderBarA:SetColor(br, bg, bb, ba)
        ui.borderBarB:SetColor(br, bg, bb, ba)
        ui.mainLabel:SetColor(tr, tg, tb, ta)
        TruePvPAlert.renderedFlashApplied = false
    end

    return true
end

OnAlertLoopTick = function()
    if ShouldHideUIForContext() then
        SetHiddenIfChanged(TruePvPAlert.root, true)
        -- On continue quand même de purger les alertes expirées pour stopper la boucle dès que possible
        local nowMs = GetFrameTimeMilliseconds()
        local corrosiveCount = PruneExpiredAlerts(nowMs)
        if not TruePvPAlert.ccActive and corrosiveCount <= 0 and not TruePvPAlert.onslaughtActive then
            StopAlertLoop()
        end
        return
    end

    local nowMs = GetFrameTimeMilliseconds()
    local hasActiveDisplay = RenderAlertState(nowMs)

    if not hasActiveDisplay then
        StopAlertLoop()
    elseif TruePvPAlert.previewMode then
        -- En mode Preview, on garde la boucle uniquement si l'alerte prévisualisée a le flash activé
        local sampleKey = (TruePvPAlert.previewSample == "Onslaught") and "onslaught"
            or ((TruePvPAlert.previewSample == "Corrosive Armor" or TruePvPAlert.previewSample == "Corrosive Armor x2") and "corrosive" or "ccDodge")
        if not TruePvPAlert.savedVars.alerts[sampleKey].flashEnabled then
            StopAlertLoop()
        end
    end
end

RefreshVisibilityAndLoop = function()
    if ShouldHideUIForContext() then
        SetHiddenIfChanged(TruePvPAlert.root, true)
        if not TruePvPAlert.ccActive and not TruePvPAlert.corrosiveActive and not TruePvPAlert.onslaughtActive then
            StopAlertLoop()
        end
        return
    end

    local nowMs = GetFrameTimeMilliseconds()
    local hasActiveDisplay = RenderAlertState(nowMs)
    if hasActiveDisplay then
        if TruePvPAlert.previewMode then
            local sampleKey = (TruePvPAlert.previewSample == "Onslaught") and "onslaught"
                or ((TruePvPAlert.previewSample == "Corrosive Armor" or TruePvPAlert.previewSample == "Corrosive Armor x2") and "corrosive" or "ccDodge")
            if TruePvPAlert.savedVars.alerts[sampleKey].flashEnabled then
                EnsureAlertLoopRunning()
            else
                StopAlertLoop()
            end
        else
            EnsureAlertLoopRunning()
        end
    else
        StopAlertLoop()
    end
end

-- ============================================================================
-- DÉCLENCHEMENT DES ALERTES & ÉCOUTE FILTRÉE CÔTÉ C++
-- ============================================================================

local function TriggerCcDodgeAlert(nowMs)
    local cfg = TruePvPAlert.savedVars.alerts.ccDodge
    if not cfg or cfg.enabled == "No" then return end
    if IsPlayerStunImmune() then return end

    TruePvPAlert.ccActive = true
    TruePvPAlert.ccEndTimeMs = nowMs + CC_DODGE_DURATION_MS

    PlayAlertSound("ccDodge", nowMs)
    RefreshVisibilityAndLoop()
end

local function TriggerCorrosiveAlert(nowMs, sourceUnitId)
    local cfg = TruePvPAlert.savedVars.alerts.corrosive
    if not cfg or cfg.enabled == "No" then return end

    local expireAt = nowMs + CORROSIVE_DURATION_MS
    local sourceKey = (sourceUnitId and sourceUnitId ~= "" and sourceUnitId ~= 0) and sourceUnitId or "unknown"
    TruePvPAlert.activeCorrosiveSources[sourceKey] = expireAt
    TruePvPAlert.corrosiveEndTimeMs = expireAt
    TruePvPAlert.corrosiveActive = true

    PlayAlertSound("corrosive", nowMs)
    RefreshVisibilityAndLoop()
end

local function TriggerOnslaughtAlert(nowMs)
    local cfg = TruePvPAlert.savedVars.alerts.onslaught
    if not cfg or cfg.enabled == "No" then return end

    TruePvPAlert.onslaughtEndTimeMs = nowMs + ONSLAUGHT_DURATION_MS
    TruePvPAlert.onslaughtActive = true

    PlayAlertSound("onslaught", nowMs)
    RefreshVisibilityAndLoop()
end

local function OnCombatEvent(
    _,
    result,
    isError,
    _,
    _,
    _,
    _,
    _,
    _,
    targetType,
    hitValue,
    _,
    _,
    _,
    sourceUnitId,
    _,
    abilityId
)
    if isError or targetType ~= COMBAT_UNIT_TYPE_PLAYER then return end

    local def = ABILITY_BY_ID[abilityId]
    if not def then return end

    local nowMs = GetFrameTimeMilliseconds()

    if def.kind == "cc" then
        if IGNORED_CC_RESULTS[result] then return end
        TriggerCcDodgeAlert(nowMs)
        return
    end

    -- Pour Corrosive Armor & Onslaught : inclut dégâts, critiques, DoTs, coups bloqués et boucliers
    if not VALID_DAMAGE_RESULTS[result] then return end
    if not hitValue or hitValue <= 0 then return end

    if def.kind == "corrosive" then
        TriggerCorrosiveAlert(nowMs, sourceUnitId)
    elseif def.kind == "onslaught" then
        TriggerOnslaughtAlert(nowMs)
    end
end

local function OnEffectChanged(_, changeType, _, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then return end

    local def = ABILITY_BY_ID[abilityId]
    if not def or def.kind ~= "cc" then return end

    TriggerCcDodgeAlert(GetFrameTimeMilliseconds())
end

-- Enregistre ou désenregistre uniquement les Ability IDs activés (zéro trafic inutile hors PvP)
SyncEventListeners = function()
    local gen = TruePvPAlert.savedVars.general
    local alerts = TruePvPAlert.savedVars.alerts
    local globallyActive = gen.enabled and (not gen.pvpOnly or TruePvPAlert.inPvPContext)

    for i = 1, #ABILITY_DEFINITIONS do
        local def = ABILITY_DEFINITIONS[i]
        local alertCfg = alerts[def.alertKey]
        local shouldListen = globallyActive and alertCfg and (alertCfg.enabled ~= "No")
        local wasListening = TruePvPAlert.registeredListeners[def.abilityId] == true

        if shouldListen and not wasListening then
            -- Filtre natif C++ : uniquement cible joueur + ID exact + pas d'erreur
            EVENT_MANAGER:RegisterForEvent(def.combatEventName, EVENT_COMBAT_EVENT, OnCombatEvent)
            EVENT_MANAGER:AddFilterForEvent(def.combatEventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
            EVENT_MANAGER:AddFilterForEvent(def.combatEventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, def.abilityId)
            EVENT_MANAGER:AddFilterForEvent(def.combatEventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)

            -- Double sécurité pour les CC via EVENT_EFFECT_CHANGED filtré côté C++ sur "player"
            if def.listenEffect then
                EVENT_MANAGER:RegisterForEvent(def.effectEventName, EVENT_EFFECT_CHANGED, OnEffectChanged)
                EVENT_MANAGER:AddFilterForEvent(def.effectEventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
                EVENT_MANAGER:AddFilterForEvent(def.effectEventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, def.abilityId)
            end

            TruePvPAlert.registeredListeners[def.abilityId] = true
        elseif not shouldListen and wasListening then
            EVENT_MANAGER:UnregisterForEvent(def.combatEventName, EVENT_COMBAT_EVENT)
            if def.listenEffect then
                EVENT_MANAGER:UnregisterForEvent(def.effectEventName, EVENT_EFFECT_CHANGED)
            end
            TruePvPAlert.registeredListeners[def.abilityId] = nil
        end
    end

    if not globallyActive then
        ClearAllActiveAlerts()
        StopAlertLoop()
        if not TruePvPAlert.previewMode then
            SetHiddenIfChanged(TruePvPAlert.root, true)
        end
    end
end

-- ============================================================================
-- MENU DE CONFIGURATION LIBADDONMENU-2.0 (STYLE TRUESTATSDISPLAYER)
-- ============================================================================

local function BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    LAM:RegisterAddonPanel("TruePvPAlertOptions", {
        type = "panel",
        name = "True PvP Alert",
        displayName = "|cff5900True PvP Alert|r",
        author = "|cff5900To|cb16754ud|c6374a8id|c1581fcef|r",
        version = TruePvPAlert.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local function CreateAlertSubmenu(submenuTitle, alertKey)
        local defCfg = defaults.alerts[alertKey]
        return {
            type = "submenu",
            name = submenuTitle,
            controls = {
                {
                    type = "dropdown",
                    name = "Active",
                    tooltip = "Enable or disable detection for this alert.",
                    choices = { "Yes", "No" },
                    getFunc = function() return TruePvPAlert.savedVars.alerts[alertKey].enabled or "Yes" end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.alerts[alertKey].enabled = v
                        if v == "No" then
                            if alertKey == "ccDodge" then
                                TruePvPAlert.ccActive = false
                                TruePvPAlert.ccEndTimeMs = 0
                            elseif alertKey == "corrosive" then
                                TruePvPAlert.corrosiveActive = false
                                TruePvPAlert.corrosiveEndTimeMs = 0
                                ClearTableInPlace(TruePvPAlert.activeCorrosiveSources)
                            elseif alertKey == "onslaught" then
                                TruePvPAlert.onslaughtActive = false
                                TruePvPAlert.onslaughtEndTimeMs = 0
                            end
                        end
                        SyncEventListeners()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defCfg.enabled,
                },
                {
                    type = "colorpicker",
                    name = "Border & Title Color",
                    getFunc = function() return GetRGBA(TruePvPAlert.savedVars.alerts[alertKey].borderColor, 1, 1, 1, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(TruePvPAlert.savedVars.alerts[alertKey], "borderColor", r, g, b, a)
                        InvalidateRenderCache()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defCfg.borderColor,
                },
                {
                    type = "colorpicker",
                    name = "Text & Timer Color",
                    getFunc = function() return GetRGBA(TruePvPAlert.savedVars.alerts[alertKey].textColor, 1, 1, 1, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(TruePvPAlert.savedVars.alerts[alertKey], "textColor", r, g, b, a)
                        InvalidateRenderCache()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defCfg.textColor,
                },
                {
                    type = "checkbox",
                    name = "Urgent Flash Effect",
                    tooltip = "Pulses the colored border (or text if border is hidden) while this alert is displayed.",
                    getFunc = function() return TruePvPAlert.savedVars.alerts[alertKey].flashEnabled end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.alerts[alertKey].flashEnabled = v
                        InvalidateRenderCache()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defCfg.flashEnabled,
                },
                {
                    type = "dropdown",
                    name = "Alert Sound",
                    tooltip = "Sound played when this alert triggers.",
                    choices = soundChoices,
                    getFunc = function() return TruePvPAlert.savedVars.alerts[alertKey].sound or "Duel Start" end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.alerts[alertKey].sound = v
                        local previewSound = soundMapping[v]
                        if previewSound and TruePvPAlert.savedVars.general.masterSound then
                            PlaySound(previewSound)
                        end
                    end,
                    default = defCfg.sound,
                },
            },
        }
    end

    local options = {
        {
            type = "checkbox",
            name = "|c00FF00Preview Mode (Adjust Position & Style)|r",
            tooltip = "Forces the alert box to stay visible while adjusting position, size, and colors.",
            getFunc = function() return TruePvPAlert.previewMode end,
            setFunc = function(v)
                TruePvPAlert.previewMode = v
                InvalidateRenderCache()
                RefreshVisibilityAndLoop()
            end,
        },
        {
            type = "dropdown",
            name = "Preview Alert Sample",
            tooltip = "Choose which alert style to preview on screen.",
            choices = previewSampleChoices,
            getFunc = function() return TruePvPAlert.previewSample end,
            setFunc = function(v)
                TruePvPAlert.previewSample = v
                InvalidateRenderCache()
                RefreshVisibilityAndLoop()
            end,
            disabled = function() return not TruePvPAlert.previewMode end,
        },
        {
            type = "submenu",
            name = "General & Conditions",
            controls = {
                {
                    type = "checkbox",
                    name = "Enable Addon",
                    tooltip = "Master switch to enable or disable all PvP alerts.",
                    getFunc = function() return TruePvPAlert.savedVars.general.enabled end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.general.enabled = v
                        SyncEventListeners()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.general.enabled,
                },
                {
                    type = "checkbox",
                    name = "PvP Zones & Duels Only",
                    tooltip = "Only listens to combat events in Cyrodiil, Imperial City, Battlegrounds, or active Duels.",
                    getFunc = function() return TruePvPAlert.savedVars.general.pvpOnly end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.general.pvpOnly = v
                        TruePvPAlert.inPvPContext = ComputePvPContext()
                        SyncEventListeners()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.general.pvpOnly,
                },
                {
                    type = "checkbox",
                    name = "Only Show In Combat",
                    getFunc = function() return TruePvPAlert.savedVars.general.combatOnly end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.general.combatOnly = v
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.general.combatOnly,
                },
                {
                    type = "checkbox",
                    name = "Hide When Dead",
                    getFunc = function() return TruePvPAlert.savedVars.general.hideWhenDead end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.general.hideWhenDead = v
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.general.hideWhenDead,
                },
                {
                    type = "checkbox",
                    name = "Master Sound Alerts",
                    tooltip = "Enables or mutes all alert sounds globally.",
                    getFunc = function() return TruePvPAlert.savedVars.general.masterSound end,
                    setFunc = function(v) TruePvPAlert.savedVars.general.masterSound = v end,
                    default = defaults.general.masterSound,
                },
            },
        },
        {
            type = "submenu",
            name = "Alert Box Layout & Style",
            controls = {
                {
                    type = "slider",
                    name = "Position X",
                    min = -1500, max = 1500, step = 5,
                    getFunc = function() return TruePvPAlert.savedVars.box.x end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.x = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.x,
                },
                {
                    type = "slider",
                    name = "Position Y",
                    min = -1000, max = 1000, step = 5,
                    getFunc = function() return TruePvPAlert.savedVars.box.y end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.y = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.y,
                },
                {
                    type = "slider",
                    name = "Width",
                    min = 140, max = 700, step = 5,
                    getFunc = function() return TruePvPAlert.savedVars.box.width end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.width = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.width,
                },
                {
                    type = "slider",
                    name = "Height",
                    min = 24, max = 200, step = 2,
                    getFunc = function() return TruePvPAlert.savedVars.box.height end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.height = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.height,
                },
                {
                    type = "checkbox",
                    name = "Show Outer Black Frame",
                    tooltip = "Shows or hides the 3px outer black frame around the alert box.",
                    getFunc = function() return TruePvPAlert.savedVars.box.showOuterFrame end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.showOuterFrame = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.showOuterFrame,
                },
                {
                    type = "slider",
                    name = "Background Opacity",
                    tooltip = "Adjusts the background opacity inside the alert box (0.0 = transparent, 1.0 = 100%).",
                    min = 0, max = 1, step = 0.1, decimals = 1,
                    getFunc = function() return TruePvPAlert.savedVars.box.bgOpacity end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.bgOpacity = math_floor(v * 10 + 0.5) / 10
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.bgOpacity,
                },
                {
                    type = "dropdown",
                    name = "Border Position",
                    choices = borderPositionChoices,
                    getFunc = function() return TruePvPAlert.savedVars.box.borderPosition or "Left & Right" end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.borderPosition = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.borderPosition,
                },
                {
                    type = "checkbox",
                    name = "Show Category Title",
                    tooltip = "Displays the small header title above the alert text.",
                    getFunc = function() return TruePvPAlert.savedVars.box.showTitle end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.showTitle = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.showTitle,
                },
                {
                    type = "checkbox",
                    name = "Show Countdown Timer",
                    tooltip = "Displays the precise remaining duration in tenths of a second.",
                    getFunc = function() return TruePvPAlert.savedVars.box.showTimer end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.showTimer = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.showTimer,
                },
                {
                    type = "dropdown",
                    name = "Font Family",
                    choices = fontChoices,
                    getFunc = function() return TruePvPAlert.savedVars.box.font end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.font = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.font,
                },
                {
                    type = "dropdown",
                    name = "Font Outline / Shadow Style",
                    choices = availableStyleChoices,
                    getFunc = function() return TruePvPAlert.savedVars.box.fontStyle end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.fontStyle = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.fontStyle,
                },
                {
                    type = "slider",
                    name = "Alert Text Font Size",
                    min = 12, max = 48, step = 1,
                    getFunc = function() return TruePvPAlert.savedVars.box.fontSize end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.fontSize = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.fontSize,
                },
                {
                    type = "slider",
                    name = "Timer Font Size",
                    min = 12, max = 44, step = 1,
                    getFunc = function() return TruePvPAlert.savedVars.box.timerFontSize end,
                    setFunc = function(v)
                        TruePvPAlert.savedVars.box.timerFontSize = v
                        ApplyBoxLayout()
                        RefreshVisibilityAndLoop()
                    end,
                    default = defaults.box.timerFontSize,
                },
            },
        },
        CreateAlertSubmenu("Priority 1: CC Dodge (Petrify / Fossilize)", "ccDodge"),
        CreateAlertSubmenu("Priority 2: Corrosive Armor", "corrosive"),
        CreateAlertSubmenu("Priority 3: Onslaught (2H Ultimate)", "onslaught"),
    }

    LAM:RegisterOptionControls("TruePvPAlertOptions", options)
end

-- ============================================================================
-- ÉVÉNEMENTS DE SCÈNES GAMEPAD, CONTEXTE PVP ET INITIALISATION
-- ============================================================================

local function OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING or newState == SCENE_SHOWN
        or newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        RefreshVisibilityAndLoop()
    end
end

-- Récupération sûre des scènes HUD/Gamepad via SCENE_MANAGER:GetScene
local function HookHudScenes()
    if not SCENE_MANAGER then return end
    for i = 1, #HUD_SCENE_NAMES do
        local sceneName = HUD_SCENE_NAMES[i]
        if not TruePvPAlert.hookedScenes[sceneName] then
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:RegisterCallback("StateChange", OnSceneStateChange)
                TruePvPAlert.hookedScenes[sceneName] = true
            end
        end
    end
end

local function OnPlayerActivated()
    HookHudScenes()
    TruePvPAlert.inPvPContext = ComputePvPContext()
    ClearAllActiveAlerts()
    SyncEventListeners()
    RefreshVisibilityAndLoop()
end

local function OnDuelStateChanged()
    TruePvPAlert.inPvPContext = ComputePvPContext()
    SyncEventListeners()
    RefreshVisibilityAndLoop()
end

local function OnCombatStateChanged()
    RefreshVisibilityAndLoop()
end

local function OnPlayerDead()
    ClearAllActiveAlerts()
    StopAlertLoop()
    RefreshVisibilityAndLoop()
end

local function OnPlayerAlive()
    RefreshVisibilityAndLoop()
end

local function OnReticleHiddenUpdate()
    RefreshVisibilityAndLoop()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    TruePvPAlert.savedVars = ZO_SavedVars:NewAccountWide("TruePvPAlertSV", 1, nil, defaults)

    CreateAlertUI()
    ApplyBoxLayout()
    HookHudScenes()
    BuildSettingsMenu()

    TruePvPAlert.inPvPContext = ComputePvPContext()
    SyncEventListeners()
    RefreshVisibilityAndLoop()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_DEAD, OnPlayerDead)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ALIVE, OnPlayerAlive)

    if EVENT_RETICLE_HIDDEN_UPDATE then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RETICLE_HIDDEN_UPDATE, OnReticleHiddenUpdate)
    end
    if EVENT_DUEL_STARTED then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_DUEL_STARTED, OnDuelStateChanged)
    end
    if EVENT_DUEL_FINISHED then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_DUEL_FINISHED, OnDuelStateChanged)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)