-- ============================================================================
-- True Imperial City
-- Suivi des 6 quartiers de la Cité impériale, timers de réapparition des boss
-- et icônes 3D sur les échelles des bases d'alliance dans les égouts.
-- Mode Console / Gamepad uniquement : pré-allocation totale au chargement,
-- zéro création/suppression de contrôles ou tables en combat, diffing UI.
-- ============================================================================

local ADDON_NAME = "TrueImperialCity"
local TIMER_LOOP_NAME = "TrueImperialCityTimerLoop"
local LADDER_3D_LOOP_NAME = "TrueImperialCity3DLoop"

local ZONE_ID_IC = 584          -- Cité impériale (surface)
local ZONE_ID_SEWERS = 643      -- Égouts impériaux (bases d'alliance incluses)

local BORDER_SIZE = 3
local NUM_DISTRICTS = 6
local NORMAL_RESPAWN_SECONDS = 900      -- 15:00
local MAYHEM_RESPAWN_SECONDS = 450      -- 07:30
local BOSS_ENGAGE_TIMEOUT_SEC = 600     -- Durée de mémorisation d'engagement sur un boss (10 min)
local KILL_DEDUP_SECONDS = 15           -- Évite un double déclenchement DIED + DIED_XP
local MAX_BOSS_NAME_CACHE = 128         -- Plafond du cache des noms d'unités en combat
local LADDER_MAX_DIST_SQ = 14400        -- 120 m au carré (masque les icônes 3D loin de la base)
local BURST_DEPTH_OFFSET_M = 0.08       -- Décalage arrière de 8 cm pour éviter le z-fighting 3D

local TrueImperialCity = {
    name = ADDON_NAME,
    version = "1.0",
    timerInterval = 1000,       -- Rafraîchissement des timers toutes les 1 s (1 Hz)
    loop3DInterval = 16,        -- Mise à jour fluide du billboarding 3D (~60 Hz dans les égouts)
    previewMode = false,
    testLadderOnSelf = false,
    currentZoneType = 0,        -- 0 = hors CI, 1 = surface CI (584), 2 = égouts (643)
    playerAlliance = 0,
    keepEventsActive = false,
    combatEventsActive = false,
    timerLoopActive = false,
    loop3DActive = false,
    hookedScenes = {},
    rowsUI = {},
    districtState = {},
    ladders3D = {},
    testLadder3D = nil,
    windowUI = nil,
}

-- Raccourcis locaux pour limiter les recherches globales dans les boucles
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_pi = math.pi
local string_format = string.format
local string_lower = string.lower
local string_find = string.find
local string_gsub = string.gsub
local type = type

local GetTimeStamp = GetTimeStamp
local GetZoneId = GetZoneId
local GetUnitZoneIndex = GetUnitZoneIndex
local GetUnitAlliance = GetUnitAlliance
local GetCurrentCampaignId = GetCurrentCampaignId
local GetKeepAlliance = GetKeepAlliance
local GetKeepUnderAttack = GetKeepUnderAttack
local GetUnitRawWorldPosition = GetUnitRawWorldPosition
local GetPlayerCameraHeading = GetPlayerCameraHeading
local WorldPositionToGuiRender3DPosition = WorldPositionToGuiRender3DPosition
local IsReticleHidden = IsReticleHidden
local ZO_ClearTable = ZO_ClearTable
local zo_sqrt = zo_sqrt

local BG_CONTEXT_LOCAL = BGQUERY_LOCAL or 1
local UNIT_TYPE_PLAYER = COMBAT_UNIT_TYPE_PLAYER or 1
local UNIT_TYPE_PLAYER_PET = COMBAT_UNIT_TYPE_PLAYER_PET or 2
local UNIT_TYPE_GROUP = COMBAT_UNIT_TYPE_GROUP or 3

-- Table regroupée des constantes statiques, textures, boss et coordonnées (préserve la limite Lua 5.1)
local CFG = {
    TEX_DISTRICT = "EsoUI/Art/MapPins/AvA_imperialDistrict_Neutral.dds",
    TEX_ATTACK_BURST = "EsoUI/Art/MapPins/AvA_attackBurst_64.dds",

    -- Ordre d'affichage fixe des 6 quartiers (keepId vérifiés en API 101051)
    DISTRICTS = {
        [1] = { keepId = 143, name = "Arboretum" },
        [2] = { keepId = 146, name = "Arena" },
        [3] = { keepId = 148, name = "Elven Gardens" },
        [4] = { keepId = 142, name = "Memorial" },
        [5] = { keepId = 141, name = "Nobles" },
        [6] = { keepId = 147, name = "Temple" },
    },

    -- Correspondance des 12 Horreurs en patrouille (FR + EN, insensible aux articles et accents)
    BOSS_PATTERNS = {
        { pattern = "malygda",           keepId = 143 }, -- Lady Malygda / Dame Malygda
        { pattern = "ysenda",            keepId = 143 }, -- Ysenda Resplendent / Ysenda la resplendissante
        { pattern = "glorgoloch",        keepId = 146 }, -- Glorgoloch the Destroyer / Glorgoloch le destructeur
        { pattern = "khrogo",            keepId = 146 }, -- King Khrogo / Roi Khrogo
        { pattern = "screeching matron", keepId = 148 }, -- The Screeching Matron (EN)
        { pattern = "matrone hurlante",  keepId = 148 }, -- La matrone hurlante (FR)
        { pattern = "zoal",              keepId = 148 }, -- Zoal the Ever-Wakeful / Zoal l'Éveillé
        { pattern = "nunatak",           keepId = 142 }, -- Nunatak
        { pattern = "volghass",          keepId = 142 }, -- Volghass
        { pattern = "amoncrul",          keepId = 141 }, -- Amoncrul
        { pattern = "thirsk",            keepId = 141 }, -- Baron Thirsk
        { pattern = "charr",             keepId = 147 }, -- Immolator Charr / Immolateur Charr
        { pattern = "mazaluhad",         keepId = 147 }, -- Mazaluhad
    },

    -- Coordonnées 3D exactes des 6 échelles dans chacune des 3 bases d'alliance (Égouts, zone 643)
    -- Indexé par allianceId : 1 = Aldmeri Dominion, 2 = Ebonheart Pact, 3 = Daggerfall Covenant
    DISTRICT_LADDERS = {
        [1] = {
            [141] = { 275361.16, 12850, 181472.99 },
            [142] = { 274020.06, 12850, 181708.23 },
            [143] = { 273615.09, 12850, 180038.41 },
            [146] = { 273539.26, 12850, 181370.65 },
            [147] = { 275242.71, 12850, 179970.38 },
            [148] = { 274850.06, 12850, 181737.74 },
        },
        [2] = {
            [141] = { 167732.30, 11179, 20981.23 },
            [142] = { 166836.60, 11179, 22796.48 },
            [143] = { 166340.68, 11179, 21422.42 },
            [146] = { 166341.71, 11179, 22326.58 },
            [147] = { 166846.57, 11179, 20972.04 },
            [148] = { 167738.94, 11179, 22792.80 },
        },
        [3] = {
            [141] = { 5910.60, 13352, 154189.31 },
            [142] = { 6177.06, 13352, 155529.24 },
            [143] = { 4475.43, 13352, 155940.81 },
            [146] = { 5808.02, 13352, 156012.89 },
            [147] = { 4414.21, 13352, 154322.96 },
            [148] = { 6175.10, 13352, 154701.49 },
        },
    },

    -- Données fictives pré-allouées pour le Mode Preview
    PREVIEW_ROWS = {
        [1] = { alliance = 1, underAttack = false, state = 1, secs = 702 }, -- Arboretum : AD, 11:42
        [2] = { alliance = 1, underAttack = true,  state = 2, secs = 198 }, -- Arena : AD sous attaque, Boss Up since 03:18
        [3] = { alliance = 2, underAttack = true,  state = 1, secs = 255 }, -- Elven Gardens : EP sous attaque, 04:15
        [4] = { alliance = 2, underAttack = false, state = 0, secs = 0   }, -- Memorial : EP, --:--
        [5] = { alliance = 3, underAttack = false, state = 2, secs = 45  }, -- Nobles : DC, Boss Up since 00:45
        [6] = { alliance = 3, underAttack = false, state = 0, secs = 0   }, -- Temple : DC, --:--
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
    fontChoices = {
        "Gamepad Medium", "Gamepad Bold", "Medium (Default)", "Bold", "Antique", "Stone Tablet", "Chat Font"
    },
    styleMapping = {
        ["Outline"]           = "outline",
        ["Thick Soft Shadow"] = "soft-shadow-thick",
        ["Thin Soft Shadow"]  = "soft-shadow-thin",
        ["Drop Shadow"]       = "shadow",
        ["None"]              = "",
    },
    availableStyleChoices = { "Outline", "Thick Soft Shadow", "Thin Soft Shadow", "Drop Shadow", "None" },
    borderPositionChoices = { "Left", "Right", "Left & Right", "Bottom", "Top", "Bottom & Top", "Hidden" },
}

-- Caches pré-alloués et bornés (zéro allocation en combat)
local CACHE = {
    keepIdToRow = {},
    bossNameCache = {},
    bossNameCacheCount = 0,
    engagedBossKeepId = {}, -- Boss touchés par le joueur ou son familier
    engagedBossTime = {},
    knownBossKeepId = {},   -- Boss touchés par le joueur, son familier ou son groupe (pour DIED_XP en healer)
    knownBossTime = {},
    mmssCache = {},
}

for i = 1, NUM_DISTRICTS do
    CACHE.keepIdToRow[CFG.DISTRICTS[i].keepId] = i
end
for s = 0, NORMAL_RESPAWN_SECONDS do
    local m = math_floor(s / 60)
    local r = s % 60
    CACHE.mmssCache[s] = string_format("%02d:%02d", m, r)
end

-- Valeurs par défaut sauvegardées (chaque fonctionnalité est activable indépendamment)
local defaults = {
    features = {
        districtHud = true,           -- Fenêtre HUD des 6 quartiers
        allianceRowBg = true,         -- Fond coloré de l'alliance propriétaire sur chaque ligne
        hudUnderAttackIcon = true,    -- Icône "sous attaque" sur chaque ligne du HUD
        bossTimers = true,            -- Suivi & affichage des timers de réapparition des boss
        showBossUpSince = true,       -- Affiche "Boss Up since ..." une fois le timer à 0
        ladders3D = true,             -- Icônes 3D des quartiers sur les échelles des égouts
        ladders3DUnderAttack = true,  -- Halo "sous attaque" sur les icônes 3D des échelles
    },
    general = {
        mayhemMode = false,           -- false = 15:00, true = 07:30 (Whitestrake's Mayhem)
    },
    window = {
        x = -620,
        y = -180,
        width = 340,
        rowHeight = 28,
        rowSpacing = 2,
        bgOpacity = 0.9,
        rowBgOpacity = 0.9,           -- Opacité du fond d'alliance sur chaque ligne (0.9 par défaut)
        showTitle = true,
        titleText = "IMPERIAL CITY",
        borderPosition = "Left",
        borderColor = { r = 0.95, g = 0.80, b = 0.15, a = 1 },
        font = "Gamepad Bold",
        fontSize = 15,
        fontStyle = "Outline",
    },
    colors = {
        ad = { r = 0.72, g = 0.56, b = 0.12, a = 1 },
        ep = { r = 0.72, g = 0.14, b = 0.14, a = 1 },
        dc = { r = 0.16, g = 0.38, b = 0.74, a = 1 },
        neutral = { r = 0.22, g = 0.22, b = 0.26, a = 1 },
        districtName = { r = 1.00, g = 1.00, b = 1.00, a = 1 },
        timerIdle = { r = 0.75, g = 0.75, b = 0.78, a = 0.90 },
        timerCountdown = { r = 1.00, g = 1.00, b = 1.00, a = 1 },
        timerBossUp = { r = 0.25, g = 1.00, b = 0.35, a = 1 },
    },
    ladders3D = {
        size = 2.2,                   -- Taille en mètres de l'icône du quartier sur l'échelle
        opacity = 0.50,               -- À moitié transparent par défaut
        heightOffset = 4.5,           -- Hauteur au-dessus du sol de l'échelle (en mètres)
        burstScale = 1.45,            -- Échelle relative du halo d'attaque derrière l'icône
    },
    timers = {
        campaignId = 0,
        kills = {},                   -- [keepId] = timestamp Unix du dernier kill/participation
    },
}

-- Déclarations anticipées
local RefreshVisibilityAndLoops
local RefreshEventSubscriptions
local RenderAllRows
local UpdateTimerLoopState
local Update3DLadderLoopState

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
    local fontPath = CFG.fontMapping[fontName] or "$(GAMEPAD_BOLD_FONT)"
    local outline = CFG.styleMapping[styleName] or "outline"
    if outline ~= "" then
        return string_format("%s|%d|%s", fontPath, size, outline)
    end
    return string_format("%s|%d", fontPath, size)
end

local function GetRespawnDurationSeconds()
    local sv = TrueImperialCity.savedVars
    if sv and sv.general and sv.general.mayhemMode then
        return MAYHEM_RESPAWN_SECONDS
    end
    return NORMAL_RESPAWN_SECONDS
end

local function GetAllianceRGB(allianceId)
    local cols = TrueImperialCity.savedVars.colors
    if allianceId == 1 then
        local r, g, b = GetRGBA(cols.ad, 0.72, 0.56, 0.12, 1)
        return r, g, b
    elseif allianceId == 2 then
        local r, g, b = GetRGBA(cols.ep, 0.72, 0.14, 0.14, 1)
        return r, g, b
    elseif allianceId == 3 then
        local r, g, b = GetRGBA(cols.dc, 0.16, 0.38, 0.74, 1)
        return r, g, b
    end
    local r, g, b = GetRGBA(cols.neutral, 0.22, 0.22, 0.26, 1)
    return r, g, b
end

local function FormatDurationMMSS(totalSeconds)
    local secs = math_max(0, math_floor(totalSeconds))
    if secs <= NORMAL_RESPAWN_SECONDS then
        return CACHE.mmssCache[secs]
    end
    local hours = math_floor(secs / 3600)
    local mins = math_floor((secs % 3600) / 60)
    local rem = secs % 60
    if hours > 0 then
        return string_format("%d:%02d:%02d", hours, mins, rem)
    end
    return string_format("%02d:%02d", mins, rem)
end

local function GetCurrentZoneType()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    if zoneId == ZONE_ID_IC then
        return 1
    elseif zoneId == ZONE_ID_SEWERS then
        return 2
    end
    return 0
end

local function IsBaseHudSceneHidden()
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

-- Identifie un des 12 boss de Cité impériale (FR ou EN) avec cache borné O(1)
local function MatchBossKeepIdByName(rawName)
    if not rawName or rawName == "" then return nil end

    local cached = CACHE.bossNameCache[rawName]
    if cached ~= nil then
        return (cached ~= false) and cached or nil
    end

    -- Retire les suffixes grammaticaux ESO (^M, ^F, ^fd...) puis compare en minuscules
    local clean = string_lower(string_gsub(rawName, "%^.*$", ""))
    local matchedKeepId = false
    for i = 1, #CFG.BOSS_PATTERNS do
        local entry = CFG.BOSS_PATTERNS[i]
        if string_find(clean, entry.pattern, 1, true) then
            matchedKeepId = entry.keepId
            break
        end
    end

    if CACHE.bossNameCacheCount >= MAX_BOSS_NAME_CACHE then
        ZO_ClearTable(CACHE.bossNameCache)
        CACHE.bossNameCacheCount = 0
    end
    CACHE.bossNameCache[rawName] = matchedKeepId
    CACHE.bossNameCacheCount = CACHE.bossNameCacheCount + 1

    return (matchedKeepId ~= false) and matchedKeepId or nil
end

-- ============================================================================
-- PRÉ-ALLOCATION DES ÉTATS ET DES CONTRÔLES UI / 3D (Chargement uniquement)
-- ============================================================================

local function InitDistrictStates()
    for i = 1, NUM_DISTRICTS do
        TrueImperialCity.districtState[i] = {
            keepId = CFG.DISTRICTS[i].keepId,
            name = CFG.DISTRICTS[i].name,
            alliance = 0,
            underAttack = false,
            killTimestamp = 0,
        }
    end
end

local function CreateOuterBlackFrame(wm, prefix, parent)
    local top = wm:CreateControl(prefix .. "OuterTop", parent, CT_TEXTURE)
    top:SetAnchor(TOPLEFT, parent, TOPLEFT, -BORDER_SIZE, -BORDER_SIZE)
    top:SetAnchor(BOTTOMRIGHT, parent, TOPRIGHT, BORDER_SIZE, 0)
    top:SetColor(0, 0, 0, 1)
    top:SetDrawTier(DT_LOW)

    local bottom = wm:CreateControl(prefix .. "OuterBottom", parent, CT_TEXTURE)
    bottom:SetAnchor(TOPLEFT, parent, BOTTOMLEFT, -BORDER_SIZE, 0)
    bottom:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, BORDER_SIZE, BORDER_SIZE)
    bottom:SetColor(0, 0, 0, 1)
    bottom:SetDrawTier(DT_LOW)

    local left = wm:CreateControl(prefix .. "OuterLeft", parent, CT_TEXTURE)
    left:SetAnchor(TOPLEFT, parent, TOPLEFT, -BORDER_SIZE, 0)
    left:SetAnchor(BOTTOMRIGHT, parent, BOTTOMLEFT, 0, 0)
    left:SetColor(0, 0, 0, 1)
    left:SetDrawTier(DT_LOW)

    local right = wm:CreateControl(prefix .. "OuterRight", parent, CT_TEXTURE)
    right:SetAnchor(TOPLEFT, parent, TOPRIGHT, 0, 0)
    right:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, BORDER_SIZE, 0)
    right:SetColor(0, 0, 0, 1)
    right:SetDrawTier(DT_LOW)
end

local function CreateMainWindowUI()
    local wm = WINDOW_MANAGER
    local prefix = ADDON_NAME .. "_Win"

    local container = wm:CreateControl(prefix .. "Container", TrueImperialCity.root, CT_CONTROL)
    container:SetHidden(true)

    CreateOuterBlackFrame(wm, prefix, container)

    local bg = wm:CreateControl(prefix .. "BG", container, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetDrawTier(DT_LOW)
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetDrawLevel(0)

    local borderBarA = wm:CreateControl(prefix .. "BorderA", container, CT_TEXTURE)
    borderBarA:SetDrawTier(DT_MEDIUM)

    local borderBarB = wm:CreateControl(prefix .. "BorderB", container, CT_TEXTURE)
    borderBarB:SetDrawTier(DT_MEDIUM)

    local titleLabel = wm:CreateControl(prefix .. "Title", container, CT_LABEL)
    titleLabel:SetDrawLayer(DL_OVERLAY)
    titleLabel:SetDrawTier(DT_HIGH)
    titleLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    titleLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    titleLabel:SetMaxLineCount(1)

    local rowsArea = wm:CreateControl(prefix .. "RowsArea", container, CT_CONTROL)
    rowsArea:SetDrawTier(DT_MEDIUM)

    TrueImperialCity.windowUI = {
        container = container,
        bg = bg,
        borderBarA = borderBarA,
        borderBarB = borderBarB,
        titleLabel = titleLabel,
        rowsArea = rowsArea,
    }

    -- Pré-allocation des 6 lignes de quartiers
    for i = 1, NUM_DISTRICTS do
        local rPrefix = ADDON_NAME .. "_Row" .. i

        local rowBox = wm:CreateControl(rPrefix .. "Box", rowsArea, CT_CONTROL)
        rowBox:SetDrawTier(DT_MEDIUM)

        -- Fond coloré de l'alliance propriétaire (opacité réglable, 0.9 par défaut)
        local rowBG = wm:CreateControl(rPrefix .. "BG", rowBox, CT_TEXTURE)
        rowBG:SetAnchorFill()
        rowBG:SetDrawTier(DT_MEDIUM)
        rowBG:SetDrawLayer(DL_BACKGROUND)
        rowBG:SetDrawLevel(1)

        -- Icône "sous attaque" (texture native de la carte)
        local attackIcon = wm:CreateControl(rPrefix .. "Attack", rowBox, CT_TEXTURE)
        attackIcon:SetTexture(CFG.TEX_ATTACK_BURST)
        attackIcon:SetColor(1, 1, 1, 1)
        attackIcon:SetDrawTier(DT_HIGH)
        attackIcon:SetDrawLayer(DL_OVERLAY)
        attackIcon:SetDrawLevel(5)
        attackIcon:SetHidden(true)

        -- Nom du quartier (en anglais)
        local nameLabel = wm:CreateControl(rPrefix .. "Name", rowBox, CT_LABEL)
        nameLabel:SetDrawTier(DT_HIGH)
        nameLabel:SetDrawLayer(DL_OVERLAY)
        nameLabel:SetDrawLevel(6)
        nameLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameLabel:SetMaxLineCount(1)
        nameLabel:SetText(CFG.DISTRICTS[i].name)

        -- Timer du boss (aligné à droite, largeur auto sans troncature)
        local timerLabel = wm:CreateControl(rPrefix .. "Timer", rowBox, CT_LABEL)
        timerLabel:SetDrawTier(DT_HIGH)
        timerLabel:SetDrawLayer(DL_OVERLAY)
        timerLabel:SetDrawLevel(6)
        timerLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        timerLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        timerLabel:SetMaxLineCount(1)

        TrueImperialCity.rowsUI[i] = {
            rowBox = rowBox,
            rowBG = rowBG,
            attackIcon = attackIcon,
            nameLabel = nameLabel,
            timerLabel = timerLabel,
            iconSize = 18,
            lastBgKey = -99,
            lastLayoutKey = -1,
            lastTimerText = nil,
            lastTimerState = -1, -- 0 = idle, 1 = countdown, 2 = boss up
        }
    end
end

-- Pré-crée une paire 3D (halo d'attaque derrière + icône du quartier devant)
local function CreateSingleLadder3D(wm, prefix, top)
    local burstTex = wm:CreateControl(prefix .. "Burst", top, CT_TEXTURE)
    burstTex:Create3DRenderSpace()
    burstTex:SetTexture(CFG.TEX_ATTACK_BURST)
    burstTex:SetDrawLevel(1)
    burstTex:Set3DRenderSpaceUsesDepthBuffer(true) -- Jamais visible à travers les murs
    burstTex:Set3DRenderSpaceOrigin(0, 0, 0)
    burstTex:SetHidden(true)

    local iconTex = wm:CreateControl(prefix .. "Icon", top, CT_TEXTURE)
    iconTex:Create3DRenderSpace()
    iconTex:SetTexture(CFG.TEX_DISTRICT)
    iconTex:SetDrawLevel(2)
    iconTex:Set3DRenderSpaceUsesDepthBuffer(true) -- Jamais visible à travers les murs
    iconTex:Set3DRenderSpaceOrigin(0, 0, 0)
    iconTex:SetHidden(true)

    return {
        burstTex = burstTex,
        iconTex = iconTex,
        lastAlliance = -1,
    }
end

local function CreateAll3DLadderControls()
    local wm = WINDOW_MANAGER
    local top = wm:CreateTopLevelWindow(ADDON_NAME .. "3DRoot")
    top:SetDrawLayer(0)
    top:SetMouseEnabled(false)
    top:SetMovable(false)
    TrueImperialCity.root3D = top

    for i = 1, NUM_DISTRICTS do
        TrueImperialCity.ladders3D[i] = CreateSingleLadder3D(wm, ADDON_NAME .. "Ladder3D_" .. i, top)
    end
    TrueImperialCity.testLadder3D = CreateSingleLadder3D(wm, ADDON_NAME .. "TestLadder3D", top)
end

-- ============================================================================
-- STYLISATION DE LA FENÊTRE ET DES ICÔNES 3D D'ÉCHELLES
-- ============================================================================

local function ApplySideBorders(container, barA, barB, borderPos, r, g, b, a)
    barA:SetColor(r, g, b, a)
    barB:SetColor(r, g, b, a)
    barA:ClearAnchors()
    barB:ClearAnchors()

    local padL, padR, padT, padB = 3, 3, 3, 3

    if borderPos == "Hidden" then
        SetHiddenIfChanged(barA, true)
        SetHiddenIfChanged(barB, true)
    elseif borderPos == "Left" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetWidth(3)
        padL = 6
    elseif borderPos == "Right" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barA:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barA:SetWidth(3)
        padR = 6
    elseif borderPos == "Left & Right" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, false)
        barA:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetWidth(3)
        barB:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barB:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barB:SetWidth(3)
        padL = 6
        padR = 6
    elseif borderPos == "Bottom" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barA:SetHeight(3)
        padB = 6
    elseif borderPos == "Top" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, true)
        barA:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barA:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barA:SetHeight(3)
        padT = 6
    elseif borderPos == "Bottom & Top" then
        SetHiddenIfChanged(barA, false)
        SetHiddenIfChanged(barB, false)
        barA:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        barA:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
        barA:SetHeight(3)
        barB:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
        barB:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
        barB:SetHeight(3)
        padB = 6
        padT = 6
    end

    return padL, padR, padT, padB
end

local function ApplyWindowVisuals()
    local ui = TrueImperialCity.windowUI
    local cfg = TrueImperialCity.savedVars.window
    local cols = TrueImperialCity.savedVars.colors
    if not ui or not cfg then return end

    local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.9
    ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
    SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

    local br, bg, bb, ba = GetRGBA(cfg.borderColor, 0.95, 0.80, 0.15, 1)
    local padL, padR, padT, padB = ApplySideBorders(ui.container, ui.borderBarA, ui.borderBarB, cfg.borderPosition or "Left", br, bg, bb, ba)

    local fontSize = cfg.fontSize or 15
    local titleFontSize = math_max(11, fontSize - 2)
    local titleH = titleFontSize + 4
    local titleGap = 3
    local rowH = cfg.rowHeight or 28
    local rowGap = cfg.rowSpacing or 2

    local rowsBlockH = (NUM_DISTRICTS * rowH) + ((NUM_DISTRICTS - 1) * rowGap)
    local titleReservedH = cfg.showTitle and (titleH + titleGap) or 0
    local totalH = padT + padB + titleReservedH + rowsBlockH

    ui.container:ClearAnchors()
    ui.container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)
    ui.container:SetDimensions(cfg.width, totalH)

    ui.titleLabel:SetFont(BuildFontString(cfg.font, titleFontSize, cfg.fontStyle))
    ui.titleLabel:SetColor(br, bg, bb, 0.95)
    ui.titleLabel:SetText(cfg.titleText or "IMPERIAL CITY")

    ui.rowsArea:ClearAnchors()
    if cfg.showTitle then
        SetHiddenIfChanged(ui.titleLabel, false)
        ui.titleLabel:ClearAnchors()
        ui.titleLabel:SetAnchor(TOPLEFT, ui.container, TOPLEFT, padL, padT)
        ui.titleLabel:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, -padR, padT)
        ui.titleLabel:SetHeight(titleH)

        ui.rowsArea:SetAnchor(TOPLEFT, ui.titleLabel, BOTTOMLEFT, 0, titleGap)
        ui.rowsArea:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, -padR, -padB)
    else
        SetHiddenIfChanged(ui.titleLabel, true)
        ui.rowsArea:SetAnchor(TOPLEFT, ui.container, TOPLEFT, padL, padT)
        ui.rowsArea:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, -padR, -padB)
    end

    local rowFont = BuildFontString(cfg.font, fontSize, cfg.fontStyle)
    local nr, ng, nb, na = GetRGBA(cols.districtName, 1, 1, 1, 1)
    local iconSz = math_max(14, math_min(rowH - 4, 24))

    for i = 1, NUM_DISTRICTS do
        local rUI = TrueImperialCity.rowsUI[i]
        local offY = (i - 1) * (rowH + rowGap)

        rUI.rowBox:ClearAnchors()
        rUI.rowBox:SetAnchor(TOPLEFT, ui.rowsArea, TOPLEFT, 0, offY)
        rUI.rowBox:SetAnchor(TOPRIGHT, ui.rowsArea, TOPRIGHT, 0, offY)
        rUI.rowBox:SetHeight(rowH)

        rUI.iconSize = iconSz
        rUI.attackIcon:ClearAnchors()
        rUI.attackIcon:SetAnchor(LEFT, rUI.rowBox, LEFT, 4, 0)
        rUI.attackIcon:SetDimensions(iconSz, iconSz)

        rUI.timerLabel:SetFont(rowFont)
        rUI.timerLabel:ClearAnchors()
        rUI.timerLabel:SetAnchor(RIGHT, rUI.rowBox, RIGHT, -6, 0)
        rUI.timerLabel:SetWidth(0)
        rUI.timerLabel:SetHeight(rowH)

        rUI.nameLabel:SetFont(rowFont)
        rUI.nameLabel:SetColor(nr, ng, nb, na)
        rUI.nameLabel:SetHeight(rowH)

        -- Invalide le diffing pour forcer le recalcul complet des couleurs et ancres
        rUI.lastBgKey = -99
        rUI.lastLayoutKey = -1
        rUI.lastTimerState = -1
    end
end

local function ApplyLadders3DVisuals()
    local cfg = TrueImperialCity.savedVars.ladders3D
    if not cfg then return end

    local size = cfg.size or 2.2
    local burstSize = size * (cfg.burstScale or 1.45)
    local alpha = cfg.opacity or 0.50

    for i = 1, NUM_DISTRICTS do
        local l = TrueImperialCity.ladders3D[i]
        if l then
            l.iconTex:Set3DLocalDimensions(size, size)
            l.burstTex:Set3DLocalDimensions(burstSize, burstSize)
            l.burstTex:SetColor(1, 1, 1, alpha)
            l.iconTex:Set3DRenderSpaceUsesDepthBuffer(true)
            l.burstTex:Set3DRenderSpaceUsesDepthBuffer(true)
            l.lastAlliance = -1
        end
    end

    local tl = TrueImperialCity.testLadder3D
    if tl then
        tl.iconTex:Set3DLocalDimensions(size, size)
        tl.burstTex:Set3DLocalDimensions(burstSize, burstSize)
        tl.burstTex:SetColor(1, 1, 1, alpha)
        tl.iconTex:Set3DRenderSpaceUsesDepthBuffer(true)
        tl.burstTex:Set3DRenderSpaceUsesDepthBuffer(true)
        tl.lastAlliance = -1
    end
end

-- ============================================================================
-- RENDU DES 6 LIGNES DE QUARTIERS (Alliance + Attaque + Timer Boss)
-- ============================================================================

local function RenderSingleRow(rowIndex, nowTimestamp)
    local rUI = TrueImperialCity.rowsUI[rowIndex]
    local st = TrueImperialCity.districtState[rowIndex]
    if not rUI or not st then return end

    local feat = TrueImperialCity.savedVars.features
    local winCfg = TrueImperialCity.savedVars.window
    local cols = TrueImperialCity.savedVars.colors

    local showTimers = (feat.bossTimers == true)
    local showBossUp = (feat.showBossUpSince ~= false)
    local alliance, underAttack, timerState, timerText

    if TrueImperialCity.previewMode then
        local p = CFG.PREVIEW_ROWS[rowIndex]
        alliance = p.alliance
        underAttack = p.underAttack
        timerState = p.state
        if timerState == 1 then
            timerText = FormatDurationMMSS(p.secs)
        elseif timerState == 2 then
            if showBossUp then
                timerText = "Boss Up since " .. FormatDurationMMSS(p.secs)
            else
                timerState = 0
                timerText = "--:--"
            end
        else
            timerText = "--:--"
        end
    else
        alliance = st.alliance
        underAttack = st.underAttack

        if showTimers and st.killTimestamp and st.killTimestamp > 0 then
            local respawnDuration = GetRespawnDurationSeconds()
            local elapsed = nowTimestamp - st.killTimestamp
            if elapsed < 0 then elapsed = 0 end

            if elapsed < respawnDuration then
                timerState = 1
                timerText = FormatDurationMMSS(respawnDuration - elapsed)
            elseif showBossUp then
                timerState = 2
                timerText = "Boss Up since " .. FormatDurationMMSS(elapsed - respawnDuration)
            else
                timerState = 0
                timerText = "--:--"
            end
        else
            timerState = 0
            timerText = "--:--"
        end
    end

    -- 1. Couleur de fond de l'alliance propriétaire (activable indépendamment)
    local rowOpacity = (winCfg.rowBgOpacity ~= nil) and winCfg.rowBgOpacity or 0.9
    local showAllianceBg = (feat.allianceRowBg == true) and (rowOpacity > 0)
    local bgKey = showAllianceBg and alliance or -2

    if rUI.lastBgKey ~= bgKey then
        rUI.lastBgKey = bgKey
        if showAllianceBg then
            local ar, ag, ab = GetAllianceRGB(alliance)
            rUI.rowBG:SetColor(ar, ag, ab, rowOpacity)
            SetHiddenIfChanged(rUI.rowBG, false)
        else
            SetHiddenIfChanged(rUI.rowBG, true)
        end
    end

    -- 2. Icône "sous attaque" & visibilité du timer -> recalcul propre des ancres du nom
    local showAttack = (feat.hudUnderAttackIcon == true) and (underAttack == true)
    local layoutKey = (showAttack and 1 or 0) + (showTimers and 2 or 0)

    if rUI.lastLayoutKey ~= layoutKey then
        rUI.lastLayoutKey = layoutKey
        SetHiddenIfChanged(rUI.attackIcon, not showAttack)
        SetHiddenIfChanged(rUI.timerLabel, not showTimers)

        rUI.nameLabel:ClearAnchors()
        if showAttack then
            rUI.nameLabel:SetAnchor(LEFT, rUI.attackIcon, RIGHT, 4, 0)
        else
            rUI.nameLabel:SetAnchor(LEFT, rUI.rowBox, LEFT, 6, 0)
        end
        if showTimers then
            rUI.nameLabel:SetAnchor(RIGHT, rUI.timerLabel, LEFT, -6, 0)
        else
            rUI.nameLabel:SetAnchor(RIGHT, rUI.rowBox, RIGHT, -6, 0)
        end
    end

    -- 3. Texte et couleur du timer (uniquement si la feature bossTimers est active)
    if showTimers then
        if rUI.lastTimerText ~= timerText then
            rUI.lastTimerText = timerText
            rUI.timerLabel:SetText(timerText)
        end

        if rUI.lastTimerState ~= timerState then
            rUI.lastTimerState = timerState
            if timerState == 1 then
                local r, g, b, a = GetRGBA(cols.timerCountdown, 1, 1, 1, 1)
                rUI.timerLabel:SetColor(r, g, b, a)
            elseif timerState == 2 then
                local r, g, b, a = GetRGBA(cols.timerBossUp, 0.25, 1, 0.35, 1)
                rUI.timerLabel:SetColor(r, g, b, a)
            else
                local r, g, b, a = GetRGBA(cols.timerIdle, 0.75, 0.75, 0.78, 0.90)
                rUI.timerLabel:SetColor(r, g, b, a)
            end
        end
    end
end

RenderAllRows = function()
    local now = GetTimeStamp()
    for i = 1, NUM_DISTRICTS do
        RenderSingleRow(i, now)
    end
end

-- ============================================================================
-- LECTURE DE L'ÉTAT DES 6 QUARTIERS ET GESTION DES TIMERS DE BOSS
-- ============================================================================

local function RefreshAllDistrictStates()
    for i = 1, NUM_DISTRICTS do
        local st = TrueImperialCity.districtState[i]
        st.alliance = GetKeepAlliance(st.keepId, BG_CONTEXT_LOCAL) or 0
        local ua = GetKeepUnderAttack(st.keepId, BG_CONTEXT_LOCAL)
        st.underAttack = (ua == true or ua == 1)
    end
    RenderAllRows()
end

local function SyncSavedTimersToMemory()
    local svTimers = TrueImperialCity.savedVars.timers
    local savedKills = svTimers and svTimers.kills
    for i = 1, NUM_DISTRICTS do
        local st = TrueImperialCity.districtState[i]
        local ts = savedKills and savedKills[st.keepId] or 0
        st.killTimestamp = (type(ts) == "number" and ts > 0) and ts or 0
    end
end

local function ResetAllBossTimers()
    local svTimers = TrueImperialCity.savedVars.timers
    if svTimers and svTimers.kills then
        ZO_ClearTable(svTimers.kills)
    end
    for i = 1, NUM_DISTRICTS do
        TrueImperialCity.districtState[i].killTimestamp = 0
    end
    RenderAllRows()
    UpdateTimerLoopState()
end

local function CheckCampaignChangeAndResetTimers()
    if TrueImperialCity.currentZoneType == 0 then return end
    local currentCampaign = GetCurrentCampaignId()
    if not currentCampaign or currentCampaign == 0 then return end

    local svTimers = TrueImperialCity.savedVars.timers
    if svTimers.campaignId and svTimers.campaignId ~= 0 and svTimers.campaignId ~= currentCampaign then
        ResetAllBossTimers()
    end
    svTimers.campaignId = currentCampaign
end

local function TriggerBossKillForKeep(keepId)
    if not TrueImperialCity.savedVars.features.bossTimers then return end
    local rowIndex = CACHE.keepIdToRow[keepId]
    if not rowIndex then return end

    local st = TrueImperialCity.districtState[rowIndex]
    local now = GetTimeStamp()

    -- Évite un double déclenchement si DIED et DIED_XP arrivent coup sur coup
    if st.killTimestamp > 0 and (now - st.killTimestamp) < KILL_DEDUP_SECONDS then
        return
    end

    st.killTimestamp = now
    TrueImperialCity.savedVars.timers.kills[keepId] = now
    RenderSingleRow(rowIndex, now)
    UpdateTimerLoopState()
end

local function HasAnyActiveBossTimer()
    for i = 1, NUM_DISTRICTS do
        if TrueImperialCity.districtState[i].killTimestamp > 0 then
            return true
        end
    end
    return false
end

local function OnTimerLoopTick()
    local feat = TrueImperialCity.savedVars.features
    if TrueImperialCity.previewMode
        or TrueImperialCity.currentZoneType == 0
        or not feat.districtHud
        or not feat.bossTimers
        or not HasAnyActiveBossTimer() then
        UpdateTimerLoopState()
        return
    end
    if not IsBaseHudSceneHidden() then
        RenderAllRows()
    end
end

UpdateTimerLoopState = function()
    local feat = TrueImperialCity.savedVars.features
    local shouldRun = (not TrueImperialCity.previewMode)
        and (TrueImperialCity.currentZoneType ~= 0)
        and (feat.districtHud == true)
        and (feat.bossTimers == true)
        and HasAnyActiveBossTimer()

    if shouldRun then
        if not TrueImperialCity.timerLoopActive then
            TrueImperialCity.timerLoopActive = true
            EVENT_MANAGER:RegisterForUpdate(TIMER_LOOP_NAME, TrueImperialCity.timerInterval, OnTimerLoopTick)
        end
    else
        if TrueImperialCity.timerLoopActive then
            TrueImperialCity.timerLoopActive = false
            EVENT_MANAGER:UnregisterForUpdate(TIMER_LOOP_NAME)
        end
    end
end

-- ============================================================================
-- BOUCLE 3D DES ICÔNES SUR LES ÉCHELLES (Égouts impériaux uniquement)
-- ============================================================================

local function UpdateSingleLadder3D(ladderObj, wx, wy, wz, prx, pry, prz, heading, heightOffset, alpha, alliance, showBurst, checkRange)
    local rx, ry, rz = WorldPositionToGuiRender3DPosition(wx, wy, wz)
    local iconY = ry + heightOffset

    local dx = rx - prx
    local dy = iconY - pry
    local dz = rz - prz
    local distSq = (dx * dx) + (dy * dy) + (dz * dz)

    if checkRange and distSq > LADDER_MAX_DIST_SQ then
        SetHiddenIfChanged(ladderObj.iconTex, true)
        SetHiddenIfChanged(ladderObj.burstTex, true)
        return
    end

    if ladderObj.lastAlliance ~= alliance then
        ladderObj.lastAlliance = alliance
        local r, g, b = GetAllianceRGB(alliance)
        ladderObj.iconTex:SetColor(r, g, b, alpha)
    end

    ladderObj.iconTex:Set3DRenderSpaceOrientation(0, heading, 0)
    ladderObj.iconTex:Set3DRenderSpaceOrigin(rx, iconY, rz)
    SetHiddenIfChanged(ladderObj.iconTex, false)

    if showBurst then
        -- Place le halo d'attaque 8 cm derrière l'icône du quartier sur l'axe caméra -> échelle
        local invDist = (distSq > 0.0001) and (BURST_DEPTH_OFFSET_M / zo_sqrt(distSq)) or 0
        ladderObj.burstTex:Set3DRenderSpaceOrientation(0, heading, 0)
        ladderObj.burstTex:Set3DRenderSpaceOrigin(
            rx + (dx * invDist),
            iconY + (dy * invDist),
            rz + (dz * invDist)
        )
        SetHiddenIfChanged(ladderObj.burstTex, false)
    else
        SetHiddenIfChanged(ladderObj.burstTex, true)
    end
end

local function HideAll3DLadders()
    for i = 1, NUM_DISTRICTS do
        local l = TrueImperialCity.ladders3D[i]
        if l then
            SetHiddenIfChanged(l.iconTex, true)
            SetHiddenIfChanged(l.burstTex, true)
        end
    end
    local tl = TrueImperialCity.testLadder3D
    if tl then
        SetHiddenIfChanged(tl.iconTex, true)
        SetHiddenIfChanged(tl.burstTex, true)
    end
end

local function On3DLadderTick()
    local feat = TrueImperialCity.savedVars.features
    local cfg = TrueImperialCity.savedVars.ladders3D
    local hudHidden = IsBaseHudSceneHidden()

    local inSewers = (TrueImperialCity.currentZoneType == 2)
    local showBaseLadders = inSewers
        and (feat.ladders3D == true)
        and (TrueImperialCity.previewMode or not hudHidden)
    local showTestLadder = TrueImperialCity.testLadderOnSelf

    if not showBaseLadders and not showTestLadder then
        HideAll3DLadders()
        return
    end

    local pZone, px, py, pz = GetUnitRawWorldPosition("player")
    if not pZone or pZone == 0 or not px then
        HideAll3DLadders()
        return
    end

    local prx, pry, prz = WorldPositionToGuiRender3DPosition(px, py, pz)
    local heading = GetPlayerCameraHeading()
    if heading > math_pi then
        heading = heading - (2 * math_pi)
    end

    local heightOffset = cfg.heightOffset or 4.5
    local alpha = cfg.opacity or 0.50
    local allowBurst = (feat.ladders3DUnderAttack == true)

    -- 1. Les 6 échelles de la base d'alliance du joueur (Égouts uniquement)
    if showBaseLadders then
        local allianceLadders = CFG.DISTRICT_LADDERS[TrueImperialCity.playerAlliance]
        if allianceLadders then
            for i = 1, NUM_DISTRICTS do
                local st = TrueImperialCity.districtState[i]
                local coords = allianceLadders[st.keepId]
                local ladderObj = TrueImperialCity.ladders3D[i]
                if coords and ladderObj then
                    UpdateSingleLadder3D(
                        ladderObj,
                        coords[1], coords[2], coords[3],
                        prx, pry, prz,
                        heading,
                        heightOffset,
                        alpha,
                        st.alliance,
                        allowBurst and st.underAttack,
                        true
                    )
                end
            end
        end
    else
        for i = 1, NUM_DISTRICTS do
            local l = TrueImperialCity.ladders3D[i]
            if l then
                SetHiddenIfChanged(l.iconTex, true)
                SetHiddenIfChanged(l.burstTex, true)
            end
        end
    end

    -- 2. Prévisualisation 3D solo sur sa propre position (option LAM2)
    local tl = TrueImperialCity.testLadder3D
    if tl then
        if showTestLadder then
            local testAlliance = (TrueImperialCity.playerAlliance > 0) and TrueImperialCity.playerAlliance or 1
            UpdateSingleLadder3D(
                tl,
                px, py, pz,
                prx, pry, prz,
                heading,
                heightOffset,
                alpha,
                testAlliance,
                allowBurst,
                false
            )
        else
            SetHiddenIfChanged(tl.iconTex, true)
            SetHiddenIfChanged(tl.burstTex, true)
        end
    end
end

Update3DLadderLoopState = function()
    local feat = TrueImperialCity.savedVars.features
    local hudHidden = IsBaseHudSceneHidden()

    local needBaseLadders = (TrueImperialCity.currentZoneType == 2)
        and (feat.ladders3D == true)
        and (TrueImperialCity.previewMode or not hudHidden)
    local needTestLadder = TrueImperialCity.testLadderOnSelf

    if needBaseLadders or needTestLadder then
        ApplyLadders3DVisuals()
        if not TrueImperialCity.loop3DActive then
            TrueImperialCity.loop3DActive = true
            EVENT_MANAGER:RegisterForUpdate(LADDER_3D_LOOP_NAME, TrueImperialCity.loop3DInterval, On3DLadderTick)
        end
        On3DLadderTick()
    else
        if TrueImperialCity.loop3DActive then
            TrueImperialCity.loop3DActive = false
            EVENT_MANAGER:UnregisterForUpdate(LADDER_3D_LOOP_NAME)
        end
        HideAll3DLadders()
    end
end

-- ============================================================================
-- ÉVÉNEMENTS DE QUARTIERS, DE COMBAT (BOSS) ET DE SCÈNES GAMEPAD
-- ============================================================================

local function OnKeepAllianceChanged(_, keepId, battlegroundContext, owningAlliance)
    if battlegroundContext ~= BG_CONTEXT_LOCAL then return end
    local rowIndex = CACHE.keepIdToRow[keepId]
    if not rowIndex then return end

    local st = TrueImperialCity.districtState[rowIndex]
    if st.alliance ~= owningAlliance then
        st.alliance = owningAlliance or 0
        if not TrueImperialCity.previewMode then
            RenderSingleRow(rowIndex, GetTimeStamp())
        end
    end
end

local function OnKeepUnderAttackChanged(_, keepId, battlegroundContext, underAttack)
    if battlegroundContext ~= BG_CONTEXT_LOCAL then return end
    local rowIndex = CACHE.keepIdToRow[keepId]
    if not rowIndex then return end

    local st = TrueImperialCity.districtState[rowIndex]
    local flag = (underAttack == true or underAttack == 1)
    if st.underAttack ~= flag then
        st.underAttack = flag
        if not TrueImperialCity.previewMode then
            RenderSingleRow(rowIndex, GetTimeStamp())
        end
    end
end

local function OnKeepsInitialized()
    RefreshAllDistrictStates()
end

-- Active/désactive les événements de quartiers (uniquement en CI/Égouts si au moins un module est actif)
local function SetKeepEventsListening(shouldListen)
    if TrueImperialCity.keepEventsActive == shouldListen then return end
    TrueImperialCity.keepEventsActive = shouldListen

    if shouldListen then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_KEEP_ALLIANCE_OWNER_CHANGED, OnKeepAllianceChanged)
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_KEEP_UNDER_ATTACK_CHANGED, OnKeepUnderAttackChanged)
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_KEEPS_INITIALIZED, OnKeepsInitialized)
    else
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_KEEP_ALLIANCE_OWNER_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_KEEP_UNDER_ATTACK_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_KEEPS_INITIALIZED)
    end
end

-- Enregistre la participation directe du joueur (ou familier) sur un boss de quartier
local function OnPlayerHitCombatEvent(_, _, isError, _, _, _, _, _, targetName, targetType, _, _, _, _, _, targetUnitId)
    if isError or not targetUnitId or targetUnitId == 0 then return end
    if targetType == UNIT_TYPE_PLAYER or targetType == UNIT_TYPE_GROUP then return end

    local keepId = MatchBossKeepIdByName(targetName)
    if keepId then
        local now = GetTimeStamp()
        CACHE.engagedBossKeepId[targetUnitId] = keepId
        CACHE.engagedBossTime[targetUnitId] = now
        CACHE.knownBossKeepId[targetUnitId] = keepId
        CACHE.knownBossTime[targetUnitId] = now
    end
end

-- Mémorise l'ID d'un boss tapé par un membre du groupe (permet à un healer de déclencher DIED_XP)
local function OnGroupHitCombatEvent(_, _, isError, _, _, _, _, _, targetName, targetType, _, _, _, _, _, targetUnitId)
    if isError or not targetUnitId or targetUnitId == 0 then return end
    if targetType == UNIT_TYPE_PLAYER or targetType == UNIT_TYPE_GROUP then return end

    local keepId = MatchBossKeepIdByName(targetName)
    if keepId then
        CACHE.knownBossKeepId[targetUnitId] = keepId
        CACHE.knownBossTime[targetUnitId] = GetTimeStamp()
    end
end

local function ClearTrackedBossUnit(targetUnitId)
    if not targetUnitId then return end
    CACHE.engagedBossKeepId[targetUnitId] = nil
    CACHE.engagedBossTime[targetUnitId] = nil
    CACHE.knownBossKeepId[targetUnitId] = nil
    CACHE.knownBossTime[targetUnitId] = nil
end

-- Déclenchement garanti lors de la mort avec gain d'XP (ESO envoie targetName == "", résolu via targetUnitId)
local function OnBossDiedXP(_, _, isError, _, _, _, _, _, targetName, targetType, _, _, _, _, _, targetUnitId)
    if isError then return end
    if targetType == UNIT_TYPE_PLAYER or targetType == UNIT_TYPE_GROUP then return end

    local keepId = MatchBossKeepIdByName(targetName)
    if not keepId and targetUnitId then
        local knownKeep = CACHE.knownBossKeepId[targetUnitId]
        if knownKeep and (GetTimeStamp() - (CACHE.knownBossTime[targetUnitId] or 0)) <= BOSS_ENGAGE_TIMEOUT_SEC then
            keepId = knownKeep
        end
    end

    if not keepId then return end
    ClearTrackedBossUnit(targetUnitId)
    TriggerBossKillForKeep(keepId)
end

-- Déclenchement de secours sur ACTION_RESULT_DIED uniquement si coup fatal ou participation directe
local function OnBossDied(_, _, isError, _, _, _, _, sourceType, targetName, targetType, _, _, _, _, _, targetUnitId)
    if isError then return end
    if targetType == UNIT_TYPE_PLAYER or targetType == UNIT_TYPE_GROUP then return end

    local engKeep = targetUnitId and CACHE.engagedBossKeepId[targetUnitId] or nil
    local engValid = (engKeep ~= nil) and ((GetTimeStamp() - (CACHE.engagedBossTime[targetUnitId] or 0)) <= BOSS_ENGAGE_TIMEOUT_SEC)
    local keepId = MatchBossKeepIdByName(targetName) or (engValid and engKeep or nil)

    if not keepId then return end

    local participated = (sourceType == UNIT_TYPE_PLAYER or sourceType == UNIT_TYPE_PLAYER_PET) or engValid
    ClearTrackedBossUnit(targetUnitId)

    if participated then
        TriggerBossKillForKeep(keepId)
    end
end

-- Active/désactive l'écoute combat des boss (uniquement en CI surface 584 + feature bossTimers active)
local function SetBossCombatEventsListening(shouldListen)
    if TrueImperialCity.combatEventsActive == shouldListen then return end
    TrueImperialCity.combatEventsActive = shouldListen

    if shouldListen then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_HitP", EVENT_COMBAT_EVENT, OnPlayerHitCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_HitP", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, UNIT_TYPE_PLAYER)

        EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_HitPet", EVENT_COMBAT_EVENT, OnPlayerHitCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_HitPet", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, UNIT_TYPE_PLAYER_PET)

        EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_HitGrp", EVENT_COMBAT_EVENT, OnGroupHitCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_HitGrp", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, UNIT_TYPE_GROUP)

        if ACTION_RESULT_DIED_XP then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_DiedXP", EVENT_COMBAT_EVENT, OnBossDiedXP)
            EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_DiedXP", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
        end

        if ACTION_RESULT_DIED then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Died", EVENT_COMBAT_EVENT, OnBossDied)
            EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Died", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED)
        end
    else
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_HitP", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_HitPet", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_HitGrp", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_DiedXP", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Died", EVENT_COMBAT_EVENT)
        ZO_ClearTable(CACHE.engagedBossKeepId)
        ZO_ClearTable(CACHE.engagedBossTime)
        ZO_ClearTable(CACHE.knownBossKeepId)
        ZO_ClearTable(CACHE.knownBossTime)
        ZO_ClearTable(CACHE.bossNameCache)
        CACHE.bossNameCacheCount = 0
    end
end

-- Met à jour les abonnements d'événements selon la zone actuelle et les features actives
RefreshEventSubscriptions = function()
    local feat = TrueImperialCity.savedVars.features
    local inICOrSewers = (TrueImperialCity.currentZoneType ~= 0)
    local inICSurface = (TrueImperialCity.currentZoneType == 1)

    local needKeeps = inICOrSewers and (feat.districtHud or feat.ladders3D)
    local needCombat = inICSurface and feat.bossTimers

    SetKeepEventsListening(needKeeps)
    SetBossCombatEventsListening(needCombat)

    if needKeeps then
        RefreshAllDistrictStates()
    end
end

-- ============================================================================
-- VISIBILITÉ GLOBALE ET SCÈNES GAMEPAD
-- ============================================================================

local function ShouldHideDistrictHUD()
    local sv = TrueImperialCity.savedVars
    if not sv or not sv.features.districtHud then return true end
    if TrueImperialCity.previewMode then return false end
    if TrueImperialCity.currentZoneType == 0 then return true end
    return IsBaseHudSceneHidden()
end

RefreshVisibilityAndLoops = function()
    local hideHud = ShouldHideDistrictHUD()
    SetHiddenIfChanged(TrueImperialCity.root, hideHud)
    if TrueImperialCity.windowUI then
        SetHiddenIfChanged(TrueImperialCity.windowUI.container, hideHud)
    end

    if not hideHud then
        RenderAllRows()
    end

    UpdateTimerLoopState()
    Update3DLadderLoopState()
end

local function OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING or newState == SCENE_SHOWN
        or newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        RefreshVisibilityAndLoops()
    end
end

local function HookHudScenes()
    if not SCENE_MANAGER then return end
    for i = 1, #CFG.HUD_SCENE_NAMES do
        local sceneName = CFG.HUD_SCENE_NAMES[i]
        if not TrueImperialCity.hookedScenes[sceneName] then
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:RegisterCallback("StateChange", OnSceneStateChange)
                TrueImperialCity.hookedScenes[sceneName] = true
            end
        end
    end
end

local function OnPlayerActivated()
    HookHudScenes()
    TrueImperialCity.currentZoneType = GetCurrentZoneType()
    TrueImperialCity.playerAlliance = GetUnitAlliance("player") or 0

    if TrueImperialCity.currentZoneType ~= 0 then
        CheckCampaignChangeAndResetTimers()
    end

    RefreshEventSubscriptions()
    RefreshVisibilityAndLoops()
end

-- ============================================================================
-- MENU DE CONFIGURATION LIBADDONMENU-2.0 (Visuel en anglais)
-- ============================================================================

local function BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    LAM:RegisterAddonPanel("TrueImperialCityOptions", {
        type = "panel",
        name = "True Imperial City",
        displayName = "|cff5900True Imperial City|r",
        author = "|cff5900To|cb16754ud|c6374a8id|c1581fcef|r",
        version = TrueImperialCity.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local sv = TrueImperialCity.savedVars
    local feat = sv.features

    local options = {
        {
            type = "checkbox",
            name = "|c00FF00Preview Mode (Adjust HUD Anywhere)|r",
            tooltip = "Displays the District HUD with sample data anywhere to adjust position and style. Also keeps 3D ladder icons visible while in the menu inside the Sewers.",
            getFunc = function() return TrueImperialCity.previewMode end,
            setFunc = function(v)
                TrueImperialCity.previewMode = v
                RefreshVisibilityAndLoops()
            end,
        },
        {
            type = "submenu",
            name = "Features (Independent Toggles)",
            controls = {
                {
                    type = "checkbox",
                    name = "Enable District HUD Window",
                    tooltip = "Shows the 6-district window inside Imperial City and Imperial Sewers (independent of 3D ladder icons).",
                    getFunc = function() return feat.districtHud end,
                    setFunc = function(v)
                        feat.districtHud = v
                        RefreshEventSubscriptions()
                        RefreshVisibilityAndLoops()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable Alliance Color Row Backgrounds",
                    tooltip = "Colors each district row background with its owning alliance color.",
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return feat.allianceRowBg end,
                    setFunc = function(v)
                        feat.allianceRowBg = v
                        ApplyWindowVisuals()
                        RenderAllRows()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable Under-Attack Icon On HUD Rows",
                    tooltip = "Displays the map attack burst icon next to districts currently under attack.",
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return feat.hudUnderAttackIcon end,
                    setFunc = function(v)
                        feat.hudUnderAttackIcon = v
                        ApplyWindowVisuals()
                        RenderAllRows()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable Boss Respawn Timers",
                    tooltip = "Tracks Patrolling Horror kills/participations and displays respawn timers on each district row.",
                    getFunc = function() return feat.bossTimers end,
                    setFunc = function(v)
                        feat.bossTimers = v
                        RefreshEventSubscriptions()
                        ApplyWindowVisuals()
                        RefreshVisibilityAndLoops()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable 'Boss Up since' Counter",
                    tooltip = "Counts up once a boss timer reaches 00:00. When disabled, expired timers reset back to --:--.",
                    disabled = function() return not feat.bossTimers end,
                    getFunc = function() return feat.showBossUpSince end,
                    setFunc = function(v)
                        feat.showBossUpSince = v
                        RenderAllRows()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable 3D Sewer Ladder Icons",
                    tooltip = "Displays 3D alliance district icons on the 6 ladders inside your alliance sewer base (independent of the HUD window).",
                    getFunc = function() return feat.ladders3D end,
                    setFunc = function(v)
                        feat.ladders3D = v
                        RefreshEventSubscriptions()
                        Update3DLadderLoopState()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable Under-Attack Burst On 3D Ladders",
                    tooltip = "Shows the map attack burst behind 3D sewer ladder icons when a district is under attack.",
                    disabled = function() return not feat.ladders3D end,
                    getFunc = function() return feat.ladders3DUnderAttack end,
                    setFunc = function(v)
                        feat.ladders3DUnderAttack = v
                        Update3DLadderLoopState()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Boss Timers Settings",
            controls = {
                {
                    type = "checkbox",
                    name = "Enable Boss Respawn Timers",
                    getFunc = function() return feat.bossTimers end,
                    setFunc = function(v)
                        feat.bossTimers = v
                        RefreshEventSubscriptions()
                        ApplyWindowVisuals()
                        RefreshVisibilityAndLoops()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Mayhem Mode (7:30 instead of 15:00)",
                    tooltip = "Switches all district boss respawn timers from 15:00 to 7:30 for Whitestrake's Mayhem.",
                    disabled = function() return not feat.bossTimers end,
                    getFunc = function() return sv.general.mayhemMode end,
                    setFunc = function(v)
                        sv.general.mayhemMode = v
                        RenderAllRows()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show 'Boss Up since' After Respawn",
                    tooltip = "Displays elapsed time since the boss respawned until the next kill.",
                    disabled = function() return not feat.bossTimers end,
                    getFunc = function() return feat.showBossUpSince end,
                    setFunc = function(v)
                        feat.showBossUpSince = v
                        RenderAllRows()
                    end,
                },
                {
                    type = "button",
                    name = "Reset All Boss Timers",
                    tooltip = "Clears all active district boss timers back to --:--.",
                    disabled = function() return not feat.bossTimers end,
                    func = function()
                        ResetAllBossTimers()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Window Layout & Style",
            controls = {
                {
                    type = "checkbox",
                    name = "Enable District HUD Window",
                    getFunc = function() return feat.districtHud end,
                    setFunc = function(v)
                        feat.districtHud = v
                        RefreshEventSubscriptions()
                        RefreshVisibilityAndLoops()
                    end,
                },
                {
                    type = "slider", name = "Position X", min = -1500, max = 1500, step = 5,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.x end,
                    setFunc = function(v) sv.window.x = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "slider", name = "Position Y", min = -1000, max = 1000, step = 5,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.y end,
                    setFunc = function(v) sv.window.y = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "slider", name = "Width", min = 220, max = 560, step = 5,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.width end,
                    setFunc = function(v) sv.window.width = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "slider", name = "Row Height", min = 20, max = 56, step = 2,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.rowHeight end,
                    setFunc = function(v) sv.window.rowHeight = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "slider", name = "Row Spacing", min = 0, max = 12, step = 1,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.rowSpacing end,
                    setFunc = function(v) sv.window.rowSpacing = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "slider", name = "Window Background Opacity", min = 0, max = 1, step = 0.1, decimals = 1,
                    tooltip = "Opacity of the dark panel background behind all rows.",
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.bgOpacity end,
                    setFunc = function(v)
                        sv.window.bgOpacity = math_floor(v * 10 + 0.5) / 10
                        ApplyWindowVisuals()
                    end,
                },
                {
                    type = "slider", name = "Alliance Row Opacity", min = 0, max = 1, step = 0.1, decimals = 1,
                    tooltip = "Opacity of each district row's owning alliance color background (default 0.9).",
                    disabled = function() return not feat.districtHud or not feat.allianceRowBg end,
                    getFunc = function() return sv.window.rowBgOpacity end,
                    setFunc = function(v)
                        sv.window.rowBgOpacity = math_floor(v * 10 + 0.5) / 10
                        ApplyWindowVisuals()
                        RenderAllRows()
                    end,
                },
                {
                    type = "checkbox", name = "Show Header Title",
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.showTitle end,
                    setFunc = function(v) sv.window.showTitle = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "dropdown", name = "Border Position", choices = CFG.borderPositionChoices,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.borderPosition end,
                    setFunc = function(v) sv.window.borderPosition = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "colorpicker", name = "Border & Title Color",
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return GetRGBA(sv.window.borderColor, 0.95, 0.80, 0.15, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.window, "borderColor", r, g, b, a)
                        ApplyWindowVisuals()
                    end,
                },
                {
                    type = "dropdown", name = "Font Family", choices = CFG.fontChoices,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.font end,
                    setFunc = function(v) sv.window.font = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "dropdown", name = "Font Outline / Shadow Style", choices = CFG.availableStyleChoices,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.fontStyle end,
                    setFunc = function(v) sv.window.fontStyle = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
                {
                    type = "slider", name = "Font Size", min = 10, max = 28, step = 1,
                    disabled = function() return not feat.districtHud end,
                    getFunc = function() return sv.window.fontSize end,
                    setFunc = function(v) sv.window.fontSize = v; ApplyWindowVisuals(); RenderAllRows() end,
                },
            },
        },
        {
            type = "submenu",
            name = "Colors (Alliances & Timers)",
            controls = {
                {
                    type = "colorpicker", name = "Aldmeri Dominion Color",
                    getFunc = function() return GetRGBA(sv.colors.ad, 0.72, 0.56, 0.12, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "ad", r, g, b, a)
                        ApplyWindowVisuals()
                        RenderAllRows()
                        ApplyLadders3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = "Ebonheart Pact Color",
                    getFunc = function() return GetRGBA(sv.colors.ep, 0.72, 0.14, 0.14, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "ep", r, g, b, a)
                        ApplyWindowVisuals()
                        RenderAllRows()
                        ApplyLadders3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = "Daggerfall Covenant Color",
                    getFunc = function() return GetRGBA(sv.colors.dc, 0.16, 0.38, 0.74, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "dc", r, g, b, a)
                        ApplyWindowVisuals()
                        RenderAllRows()
                        ApplyLadders3DVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = "District Name Text Color",
                    getFunc = function() return GetRGBA(sv.colors.districtName, 1, 1, 1, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "districtName", r, g, b, a)
                        ApplyWindowVisuals()
                    end,
                },
                {
                    type = "colorpicker", name = "Idle Timer Color (--:--)",
                    getFunc = function() return GetRGBA(sv.colors.timerIdle, 0.75, 0.75, 0.78, 0.90) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "timerIdle", r, g, b, a)
                        ApplyWindowVisuals()
                        RenderAllRows()
                    end,
                },
                {
                    type = "colorpicker", name = "Countdown Timer Color",
                    getFunc = function() return GetRGBA(sv.colors.timerCountdown, 1, 1, 1, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "timerCountdown", r, g, b, a)
                        ApplyWindowVisuals()
                        RenderAllRows()
                    end,
                },
                {
                    type = "colorpicker", name = "Boss Up Timer Color",
                    getFunc = function() return GetRGBA(sv.colors.timerBossUp, 0.25, 1.00, 0.35, 1) end,
                    setFunc = function(r, g, b, a)
                        SetColorInPlace(sv.colors, "timerBossUp", r, g, b, a)
                        ApplyWindowVisuals()
                        RenderAllRows()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Sewer Ladders 3D Icons",
            controls = {
                {
                    type = "checkbox",
                    name = "Enable 3D Ladder Icons (Sewers Only)",
                    tooltip = "Displays each district's alliance map icon in 3D on the 6 ladders inside your alliance sewer base. Always faces camera and never renders through walls.",
                    getFunc = function() return feat.ladders3D end,
                    setFunc = function(v)
                        feat.ladders3D = v
                        RefreshEventSubscriptions()
                        Update3DLadderLoopState()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Under-Attack Burst On 3D Ladders",
                    tooltip = "Adds the map under-attack burst behind the 3D icon when a district is under attack.",
                    disabled = function() return not feat.ladders3D end,
                    getFunc = function() return feat.ladders3DUnderAttack end,
                    setFunc = function(v)
                        feat.ladders3DUnderAttack = v
                        Update3DLadderLoopState()
                    end,
                },
                {
                    type = "checkbox",
                    name = "|c00FF00Test 3D Ladder Icon On Self|r",
                    tooltip = "Temporarily spawns a sample district icon at your location to adjust size, height, and opacity anywhere.",
                    getFunc = function() return TrueImperialCity.testLadderOnSelf end,
                    setFunc = function(v)
                        TrueImperialCity.testLadderOnSelf = v
                        Update3DLadderLoopState()
                    end,
                },
                {
                    type = "slider", name = "Icon Size (m)", min = 0.5, max = 6.0, step = 0.1, decimals = 1,
                    disabled = function() return not feat.ladders3D and not TrueImperialCity.testLadderOnSelf end,
                    getFunc = function() return sv.ladders3D.size end,
                    setFunc = function(v)
                        sv.ladders3D.size = math_floor(v * 10 + 0.5) / 10
                        ApplyLadders3DVisuals()
                    end,
                },
                {
                    type = "slider", name = "Icon Opacity", min = 0.10, max = 1.00, step = 0.05, decimals = 2,
                    tooltip = "Adjusts transparency of the 3D ladder icons (0.50 = half-transparent).",
                    disabled = function() return not feat.ladders3D and not TrueImperialCity.testLadderOnSelf end,
                    getFunc = function() return sv.ladders3D.opacity end,
                    setFunc = function(v)
                        sv.ladders3D.opacity = math_floor(v * 100 + 0.5) / 100
                        ApplyLadders3DVisuals()
                    end,
                },
                {
                    type = "slider", name = "Vertical Height Offset (m)", min = 1.0, max = 10.0, step = 0.1, decimals = 1,
                    tooltip = "Height of the 3D icon above the ladder base floor.",
                    disabled = function() return not feat.ladders3D and not TrueImperialCity.testLadderOnSelf end,
                    getFunc = function() return sv.ladders3D.heightOffset end,
                    setFunc = function(v)
                        sv.ladders3D.heightOffset = math_floor(v * 10 + 0.5) / 10
                    end,
                },
                {
                    type = "slider", name = "Under-Attack Burst Scale", min = 1.00, max = 2.00, step = 0.05, decimals = 2,
                    tooltip = "Relative scale of the under-attack starburst behind the district icon.",
                    disabled = function() return (not feat.ladders3D and not TrueImperialCity.testLadderOnSelf) or not feat.ladders3DUnderAttack end,
                    getFunc = function() return sv.ladders3D.burstScale end,
                    setFunc = function(v)
                        sv.ladders3D.burstScale = math_floor(v * 100 + 0.5) / 100
                        ApplyLadders3DVisuals()
                    end,
                },
            },
        },
    }

    LAM:RegisterOptionControls("TrueImperialCityOptions", options)
end

-- ============================================================================
-- INITIALISATION
-- ============================================================================

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    TrueImperialCity.savedVars = ZO_SavedVars:NewAccountWide("TrueImperialCitySV", 2, nil, defaults)

    InitDistrictStates()
    SyncSavedTimersToMemory()

    local wm = WINDOW_MANAGER
    TrueImperialCity.root = wm:CreateTopLevelWindow(ADDON_NAME .. "Root")
    TrueImperialCity.root:SetAnchorFill()
    TrueImperialCity.root:SetMouseEnabled(false)
    TrueImperialCity.root:SetMovable(false)
    TrueImperialCity.root:SetDrawTier(DT_HIGH)

    CreateMainWindowUI()
    CreateAll3DLadderControls()

    ApplyWindowVisuals()
    ApplyLadders3DVisuals()
    HookHudScenes()
    BuildSettingsMenu()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    if EVENT_RETICLE_HIDDEN_UPDATE then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RETICLE_HIDDEN_UPDATE, RefreshVisibilityAndLoops)
    end

    OnPlayerActivated()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)