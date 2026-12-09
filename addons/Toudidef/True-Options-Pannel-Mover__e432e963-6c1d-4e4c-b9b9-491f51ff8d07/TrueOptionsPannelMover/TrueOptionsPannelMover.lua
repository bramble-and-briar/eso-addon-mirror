-- ============================================================================
-- TrueOptionsPannelMover
-- Déplacement des panneaux d'options et de l'alerte de retrait de zone
-- Mode Console / Gamepad uniquement (API 101051)
-- Pré-allocation complète au chargement, zéro allocation en combat
-- ============================================================================

local ADDON_NAME = "TrueOptionsPannelMover"

local TOPM = {
    name = ADDON_NAME,
    version = "1.0",
    previewMode = false,
    root = nil,
    previews = {},
    hookedControls = {},
    hookedScenes = {},
    areaRemovalContainers = {}, -- Stocke les conteneurs natifs Alive / Dead pré-résolus
}

-- Exposition globale pour compatibilité
TrueOptionsPannelMover = TOPM

-- Raccourcis locaux
local math_floor = math.floor
local math_max = math.max
local type = type

-- Dimensions des boîtes de prévisualisation
local PREVIEW_WIDTH = 350
local PREVIEW_HEIGHT = 100
local PREVIEW_HALF_HEIGHT = 50

-- Décalage vertical interne de ZO_PlayerToPlayerAreaPromptContainer (offsetY = -285 en XML natif)
local OPTIONS_PANEL_Y_COMPENSATION = 280

-- Scènes Gamepad / HUD surveillées via SCENE_MANAGER:GetScene
local HUD_SCENE_NAMES = {
    "gamepad_hud_scene",
    "gamepad_hud",
}

-- Valeurs par défaut sauvegardées
local defaults = {
    panels = {
        options = {
            enabled = "Yes",
            x = 960,
            y = 540,
        },
        areaRemoval = {
            enabled = "Yes",
            x = 960,
            y = 420,
        },
    },
    subtitles = {
        keepAtBottom = true,
        bottomMargin = 250,
    },
}

-- ============================================================================
-- UTILITAIRES SANS ALLOCATION
-- ============================================================================

local function SetHiddenIfChanged(ctrl, hidden)
    if ctrl and ctrl:IsControlHidden() ~= hidden then
        ctrl:SetHidden(hidden)
    end
end

local function GetScreenDimensions()
    local w = math_floor(GuiRoot:GetWidth())
    local h = math_floor(GuiRoot:GetHeight())
    if w <= 0 then w = 1920 end
    if h <= 0 then h = 1080 end
    return w, h
end

-- ============================================================================
-- CRÉATION DES CADRES DE PRÉVISUALISATION (Pré-alloués au chargement)
-- ============================================================================

local function CreatePreviewFrame(key, titleText, subtitleText, r, g, b)
    local wm = WINDOW_MANAGER
    local ctrlPrefix = "TOPM_Preview_" .. key

    local container = wm:CreateControl(ctrlPrefix, TOPM.root, CT_CONTROL)
    container:SetDimensions(PREVIEW_WIDTH, PREVIEW_HEIGHT)
    container:SetDrawLayer(DL_OVERLAY)
    container:SetDrawTier(DT_HIGH)
    container:SetHidden(true)

    -- Fond semi-transparent avec bordure blanche fine
    local bg = wm:CreateControl(ctrlPrefix .. "_BG", container, CT_BACKDROP)
    bg:SetAnchorFill()
    bg:SetCenterColor(r, g, b, 0.55)
    bg:SetEdgeColor(1, 1, 1, 1)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    -- Titre principal du cadre (visuel en anglais, police Gamepad)
    local title = wm:CreateControl(ctrlPrefix .. "_Title", container, CT_LABEL)
    title:SetFont("$(GAMEPAD_BOLD_FONT)|20|outline")
    title:SetColor(1, 1, 1, 1)
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetAnchor(TOPLEFT, container, TOPLEFT, 8, 18)
    title:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 18)
    title:SetText(titleText)

    -- Sous-titre descriptif
    local subtitle = wm:CreateControl(ctrlPrefix .. "_Subtitle", container, CT_LABEL)
    subtitle:SetFont("$(GAMEPAD_MEDIUM_FONT)|15|outline")
    subtitle:SetColor(0.92, 0.92, 0.92, 0.95)
    subtitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    subtitle:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    subtitle:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 6)
    subtitle:SetAnchor(TOPRIGHT, title, BOTTOMRIGHT, 0, 6)
    subtitle:SetText(subtitleText)

    TOPM.previews[key] = {
        container = container,
        bg = bg,
        title = title,
        subtitle = subtitle,
    }
end

local function CreateAllPreviewFrames()
    local wm = WINDOW_MANAGER

    local root = wm:CreateTopLevelWindow("TOPM_PreviewRoot")
    root:SetAnchorFill()
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    root:SetDrawLayer(DL_OVERLAY)
    root:SetDrawTier(DT_HIGH)
    root:SetHidden(true)
    TOPM.root = root

    CreatePreviewFrame("options", "OPTIONS PANELS", "Prompts / Invites / Ready Check", 0.90, 0.15, 0.15)
    CreatePreviewFrame("areaRemoval", "AREA REMOVAL WARNING", "Removing From Area Countdown", 0.15, 0.55, 0.95)
end

-- ============================================================================
-- GESTION DU PREVIEW MODE (Modèle calqué sur TrueStatsDisplayer)
-- ============================================================================

local function ShouldHidePreview()
    -- En Preview Mode, on force l'affichage par-dessus les réglages
    if TOPM.previewMode then
        return false
    end
    return true
end

local function RefreshPreviewVisibility()
    local hideAll = ShouldHidePreview()
    SetHiddenIfChanged(TOPM.root, hideAll)

    if hideAll then
        return
    end

    local panelsCfg = TOPM.savedVars.panels

    local optPreview = TOPM.previews.options
    if optPreview then
        SetHiddenIfChanged(optPreview.container, panelsCfg.options.enabled == "No")
    end

    local areaPreview = TOPM.previews.areaRemoval
    if areaPreview then
        SetHiddenIfChanged(areaPreview.container, panelsCfg.areaRemoval.enabled == "No")
    end
end

-- ============================================================================
-- POSITIONNEMENT DES CADRES ET DES PANNEAUX NATIFS
-- ============================================================================

local function UpdateOptionsPanelsPosition()
    local cfg = TOPM.savedVars.panels.options
    local x = math_max(0, cfg.x)
    local y = math_max(0, cfg.y)

    -- Mise à jour du cadre de prévisualisation
    local preview = TOPM.previews.options
    if preview then
        preview.container:ClearAnchors()
        preview.container:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
    end

    -- Placement du panneau natif ZO_PlayerToPlayerArea (uniquement si actif)
    if cfg.enabled ~= "No" and ZO_PlayerToPlayerArea then
        ZO_PlayerToPlayerArea:ClearAnchors()
        ZO_PlayerToPlayerArea:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y + OPTIONS_PANEL_Y_COMPENSATION)
    end
end

local function UpdateAreaRemovalPosition()
    local cfg = TOPM.savedVars.panels.areaRemoval
    local x = math_max(0, cfg.x)
    local y = math_max(0, cfg.y)

    -- Mise à jour du cadre de prévisualisation
    local preview = TOPM.previews.areaRemoval
    if preview then
        preview.container:ClearAnchors()
        preview.container:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
    end

    -- Placement des conteneurs natifs ZO_InstanceKickWarning (Alive et Dead)
    -- Le contenu de Container se développe vers le haut depuis son ancre BOTTOM
    if cfg.enabled ~= "No" then
        local containers = TOPM.areaRemovalContainers
        local targetBottomY = y + PREVIEW_HALF_HEIGHT
        for i = 1, #containers do
            local container = containers[i]
            if container then
                container:ClearAnchors()
                container:SetAnchor(BOTTOM, GuiRoot, TOPLEFT, x, targetBottomY)
            end
        end
    end
end

local function UpdateSubtitlesPosition()
    local subCfg = TOPM.savedVars.subtitles
    if not subCfg.keepAtBottom or not ZO_Subtitles then
        return
    end

    -- Ancrage en coordonnées strictement positives depuis TOPLEFT pour éviter tout offset négatif
    local screenW, screenH = GetScreenDimensions()
    local centerX = math_floor(screenW * 0.5)
    local targetY = math_max(0, screenH - (subCfg.bottomMargin or 250))

    ZO_Subtitles:ClearAnchors()
    ZO_Subtitles:SetAnchor(BOTTOM, GuiRoot, TOPLEFT, centerX, targetY)
end

local function UpdateAllPositions()
    UpdateOptionsPanelsPosition()
    UpdateAreaRemovalPosition()
    UpdateSubtitlesPosition()
end

-- ============================================================================
-- HOOKS SÉCURISÉS CONSOLE (ZO_PreHookHandler) & SCÈNES GAMEPAD
-- ============================================================================

local function HookControlDisplay(ctrl, callback)
    if not ctrl or TOPM.hookedControls[ctrl] then
        return
    end
    TOPM.hookedControls[ctrl] = true
    ZO_PreHookHandler(ctrl, "OnShow", callback)
    ZO_PreHookHandler(ctrl, "OnEffectivelyShown", callback)
end

local function OnOptionsPanelShown()
    UpdateOptionsPanelsPosition()
    UpdateSubtitlesPosition()
end

local function OnAreaRemovalShown()
    UpdateAreaRemovalPosition()
end

local function OnSubtitlesShown()
    UpdateSubtitlesPosition()
end

local function RegisterAreaRemovalControl(topControl)
    if not topControl then return end

    local container = topControl:GetNamedChild("Container")
    if container then
        -- Vérifie qu'on ne l'ajoute pas en double
        local alreadyAdded = false
        for i = 1, #TOPM.areaRemovalContainers do
            if TOPM.areaRemovalContainers[i] == container then
                alreadyAdded = true
                break
            end
        end
        if not alreadyAdded then
            TOPM.areaRemovalContainers[#TOPM.areaRemovalContainers + 1] = container
        end
        HookControlDisplay(container, OnAreaRemovalShown)
    end

    HookControlDisplay(topControl, OnAreaRemovalShown)
end

local function ResolveAndHookNativeControls()
    -- 1. Panneau natif des invites / ready check / résurrection / votes
    if ZO_PlayerToPlayerArea then
        HookControlDisplay(ZO_PlayerToPlayerArea, OnOptionsPanelShown)
    end

    -- 2. Panneaux natifs de retrait de zone (vivant et mort)
    RegisterAreaRemovalControl(ZO_InstanceKickWarning_Alive)
    RegisterAreaRemovalControl(ZO_InstanceKickWarning_Dead)

    -- 3. Sous-titres (nativement ancrés sur ZO_PlayerToPlayerAreaPromptContainer)
    if ZO_Subtitles then
        HookControlDisplay(ZO_Subtitles, OnSubtitlesShown)
    end
end

local function OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING or newState == SCENE_SHOWN then
        UpdateAllPositions()
        RefreshPreviewVisibility()
    elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        RefreshPreviewVisibility()
    end
end

-- Récupération sécurisée des scènes HUD Gamepad via SCENE_MANAGER:GetScene
local function HookHudScenes()
    if not SCENE_MANAGER then return end
    for i = 1, #HUD_SCENE_NAMES do
        local sceneName = HUD_SCENE_NAMES[i]
        if not TOPM.hookedScenes[sceneName] then
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:RegisterCallback("StateChange", OnSceneStateChange)
                TOPM.hookedScenes[sceneName] = true
            end
        end
    end
end

-- ============================================================================
-- MENU DE CONFIGURATION LIBADDONMENU-2.0 (AVEC SUBMENUS)
-- ============================================================================

local function BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local screenW, screenH = GetScreenDimensions()

    LAM:RegisterAddonPanel(ADDON_NAME .. "Options", {
        type = "panel",
        name = "True Options Pannel Mover",
        displayName = "|cff5900True Options Pannel Mover|r",
        author = "|cff5900To|cb16754ud|c6374a8id|c1581fcef|r",
        version = TOPM.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local options = {
        {
            type = "checkbox",
            name = "|c00FF00Preview Mode (Adjust Positions)|r",
            tooltip = "Forces enabled preview frames to show on screen while adjusting positions in settings.",
            getFunc = function() return TOPM.previewMode end,
            setFunc = function(v)
                TOPM.previewMode = v
                RefreshPreviewVisibility()
            end,
        },
        {
            type = "submenu",
            name = "Options Panels",
            controls = {
                {
                    type = "description",
                    text = "Moves interactive prompt panels (Group Invites, LFG Ready Check, Resurrect, Group Election).",
                },
                {
                    type = "dropdown",
                    name = "Active",
                    tooltip = "Enable or disable custom positioning for Options Panels. Disabling requires a UI reload to restore ESO's default position.",
                    choices = { "Yes", "No" },
                    getFunc = function() return TOPM.savedVars.panels.options.enabled or "Yes" end,
                    setFunc = function(v)
                        TOPM.savedVars.panels.options.enabled = v
                        UpdateOptionsPanelsPosition()
                        RefreshPreviewVisibility()
                    end,
                    default = defaults.panels.options.enabled,
                },
                {
                    type = "slider",
                    name = "Position X (Horizontal)",
                    min = 0,
                    max = screenW,
                    step = 5,
                    getFunc = function() return TOPM.savedVars.panels.options.x end,
                    setFunc = function(v)
                        TOPM.savedVars.panels.options.x = v
                        UpdateOptionsPanelsPosition()
                        UpdateSubtitlesPosition()
                    end,
                    default = defaults.panels.options.x,
                },
                {
                    type = "slider",
                    name = "Position Y (Vertical)",
                    min = 0,
                    max = screenH,
                    step = 5,
                    getFunc = function() return TOPM.savedVars.panels.options.y end,
                    setFunc = function(v)
                        TOPM.savedVars.panels.options.y = v
                        UpdateOptionsPanelsPosition()
                        UpdateSubtitlesPosition()
                    end,
                    default = defaults.panels.options.y,
                },
            },
        },
        {
            type = "submenu",
            name = "Area Removal Warning",
            controls = {
                {
                    type = "description",
                    text = "Moves the 'Removing from area...' countdown frame (both when alive and when dead).",
                },
                {
                    type = "dropdown",
                    name = "Active",
                    tooltip = "Enable or disable custom positioning for the Area Removal Warning. Disabling requires a UI reload to restore ESO's default position.",
                    choices = { "Yes", "No" },
                    getFunc = function() return TOPM.savedVars.panels.areaRemoval.enabled or "Yes" end,
                    setFunc = function(v)
                        TOPM.savedVars.panels.areaRemoval.enabled = v
                        UpdateAreaRemovalPosition()
                        RefreshPreviewVisibility()
                    end,
                    default = defaults.panels.areaRemoval.enabled,
                },
                {
                    type = "slider",
                    name = "Position X (Horizontal)",
                    min = 0,
                    max = screenW,
                    step = 5,
                    getFunc = function() return TOPM.savedVars.panels.areaRemoval.x end,
                    setFunc = function(v)
                        TOPM.savedVars.panels.areaRemoval.x = v
                        UpdateAreaRemovalPosition()
                    end,
                    default = defaults.panels.areaRemoval.x,
                },
                {
                    type = "slider",
                    name = "Position Y (Vertical)",
                    min = 0,
                    max = screenH,
                    step = 5,
                    getFunc = function() return TOPM.savedVars.panels.areaRemoval.y end,
                    setFunc = function(v)
                        TOPM.savedVars.panels.areaRemoval.y = v
                        UpdateAreaRemovalPosition()
                    end,
                    default = defaults.panels.areaRemoval.y,
                },
                {
                    type = "button",
                    name = "Copy Options Panels Position",
                    tooltip = "Copies X and Y coordinates from Options Panels to Area Removal Warning.",
                    func = function()
                        TOPM.savedVars.panels.areaRemoval.x = TOPM.savedVars.panels.options.x
                        TOPM.savedVars.panels.areaRemoval.y = TOPM.savedVars.panels.options.y
                        UpdateAreaRemovalPosition()
                    end,
                    width = "full",
                },
            },
        },
        {
            type = "submenu",
            name = "Subtitles Protection",
            controls = {
                {
                    type = "description",
                    text = "ESO natively anchors subtitles to the prompt area. Keep this enabled to hold subtitles near the bottom of the screen.",
                },
                {
                    type = "checkbox",
                    name = "Keep Subtitles at Bottom",
                    getFunc = function() return TOPM.savedVars.subtitles.keepAtBottom end,
                    setFunc = function(v)
                        TOPM.savedVars.subtitles.keepAtBottom = v
                        UpdateSubtitlesPosition()
                    end,
                    default = defaults.subtitles.keepAtBottom,
                },
                {
                    type = "slider",
                    name = "Bottom Margin (Pixels)",
                    min = 0,
                    max = 600,
                    step = 10,
                    disabled = function() return not TOPM.savedVars.subtitles.keepAtBottom end,
                    getFunc = function() return TOPM.savedVars.subtitles.bottomMargin end,
                    setFunc = function(v)
                        TOPM.savedVars.subtitles.bottomMargin = v
                        UpdateSubtitlesPosition()
                    end,
                    default = defaults.subtitles.bottomMargin,
                },
            },
        },
    }

    LAM:RegisterOptionControls(ADDON_NAME .. "Options", options)
end

-- ============================================================================
-- MIGRATION DES SAVEDVARIABLES & INITIALISATION
-- ============================================================================

local function MigrateSavedVars()
    local sv = TOPM.savedVars
    if not sv then return end

    -- Migration de l'ancien format { x, y } vers panels.options
    if type(sv.x) == "number" then
        sv.panels.options.x = sv.x
        sv.x = nil
    end
    if type(sv.y) == "number" then
        sv.panels.options.y = sv.y
        sv.y = nil
    end
end

local function OnPlayerActivated()
    HookHudScenes()
    ResolveAndHookNativeControls()
    UpdateAllPositions()
    RefreshPreviewVisibility()
end

local function OnAddOnLoaded(_, addedName)
    if addedName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    TOPM.savedVars = ZO_SavedVars:NewAccountWide("TrueOptionsPannelMover_Data", 1, nil, defaults)
    MigrateSavedVars()

    CreateAllPreviewFrames()
    ResolveAndHookNativeControls()
    HookHudScenes()
    BuildSettingsMenu()
    UpdateAllPositions()
    RefreshPreviewVisibility()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_SCREEN_RESIZED, UpdateAllPositions)

    if EVENT_GAMEPAD_PREFERRED_MODE_CHANGED then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, UpdateAllPositions)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)