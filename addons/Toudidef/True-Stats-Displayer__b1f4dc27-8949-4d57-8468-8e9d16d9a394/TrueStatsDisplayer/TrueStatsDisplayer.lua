-- ============================================================================
-- TrueStatsDisplayer
-- Addon de suivi des statistiques en temps réel (Console / Gamepad uniquement)
-- Optimisé pour réduire au minimum les allocations Lua et la pression GC
-- ============================================================================

local ADDON_NAME = "TrueStatsDisplayer"
local MAIN_LOOP_NAME = "TrueStatsDisplayerLoop"
local ANIM_LOOP_NAME = "TrueStatsDisplayerAnimLoop"

local TrueStatsDisplayer = {
    name = ADDON_NAME,
    version = "1.0",
    updateInterval = 200,       -- Rafraîchissement des stats toutes les 200 ms (5 Hz)
    animInterval = 50,          -- Cadence de l'animation de défilement (20 Hz)
    cpCheckInterval = 5000,     -- Vérification de secours des CP équipés (5 s)
    previewMode = false,
    mainLoopActive = false,
    animLoopActive = false,
    targetEventsActive = false,
    anyTrackerEnabled = true,
    needsTargetScan = true,
    targetBuffsDirty = true,
    hasCachedTargetMods = false,
    cpBackstabber = false,
    cpForceOfNature = false,
    lastCpCheckTime = 0,
    lastEnemyTargetTime = 0,
    cachedTargetPenMod = 0,
    cachedTargetCritMod = 0,
    cachedFonPenMod = 0,
    trackers = {},
    animSlots = {},
    hookedScenes = {},
}

-- Raccourcis locaux pour limiter les recherches globales dans les boucles
local math_floor = math.floor
local math_max = math.max
local string_format = string.format
local pairs = pairs
local type = type

local GetFrameTimeMilliseconds = GetFrameTimeMilliseconds
local GetPlayerStat = GetPlayerStat
local GetAdvancedStatValue = GetAdvancedStatValue
local GetSlotBoundId = GetSlotBoundId
local DoesUnitExist = DoesUnitExist
local IsUnitPlayer = IsUnitPlayer
local IsUnitAttackable = IsUnitAttackable
local GetNumBuffs = GetNumBuffs
local GetUnitBuffInfo = GetUnitBuffInfo
local IsUnitInCombat = IsUnitInCombat
local IsUnitDead = IsUnitDead
local IsReticleHidden = IsReticleHidden

local BORDER_SIZE = 3
local VERTICAL_LINE_GAP = 1
local TITLE_BOTTOM_GAP = 0
local CRIT_CHANCE_DIVISOR = 219.12
local CRIT_RESIST_DIVISOR = 66
local BASE_CRIT_DAMAGE = 50

-- Ordre fixe des trackers (évite d'itérer sur d'éventuelles clés obsolètes des SavedVariables)
local TRACKER_KEYS = {
    "resistances",
    "damage",
    "critical",
    "critResist",
    "penetration",
    "recoveries",
}

-- Scènes Gamepad / HUD surveillées pour la visibilité
local HUD_SCENE_NAMES = {
    "gamepad_hud_scene",
    "gamepad_hud",
    "hud",
    "battleground_scoreboard",
}

-- Tables de débuffs sur la cible (reticleover)
local TARGET_CRIT_DEBUFFS = {
    [142610] = 5,   -- Flame Weakness
    [142652] = 5,   -- Frost Weakness
    [142653] = 5,   -- Shock Weakness
    [181606] = 15,  -- Elemental Catalyst (Target Dummy)
    [145975] = 10,  -- Minor Brittle
    [145977] = 20,  -- Major Brittle
}

local TARGET_PEN_DEBUFFS = {
    [61742]  = 2974, -- Minor Breach
    [61743]  = 5948, -- Major Breach
    [120007] = 2108, -- Infused Crusher (Dummy)
    [17906]  = 2108, -- Infused Crusher
    [120018] = 6000, -- Roar of Alkosh (Dummy)
    [76667]  = 6000, -- Roar of Alkosh
    [159288] = 3541, -- Crimson Oath
    [143808] = 1000, -- Crystal Weapon
    [187742] = 2200, -- Runic Sunder
}

local TARGET_FON_STATUS_EFFECTS = {
    [18084]  = 660,  -- Burning
    [21929]  = 660,  -- Poisoned
    [148801] = 660,  -- Hemorrhaging
    [88401]  = 660,  -- Minor Magickasteal
    [145875] = 660,  -- Minor Brittle
    [79717]  = 660,  -- Minor Vulnerability
    [61742]  = 660,  -- Minor Breach
    [61726]  = 660,  -- Minor Defile
}

-- Pré-construction unique des filtres EVENT_EFFECT_CHANGED (zéro allocation en combat)
local TRACKED_EFFECT_FILTERS = {}
do
    local seen = {}
    local function AddFilterSource(tbl)
        for abilityId in pairs(tbl) do
            if not seen[abilityId] then
                seen[abilityId] = true
                TRACKED_EFFECT_FILTERS[#TRACKED_EFFECT_FILTERS + 1] = {
                    abilityId = abilityId,
                    eventName = string_format("%s_Eff_%d", ADDON_NAME, abilityId),
                }
            end
        end
    end
    AddFilterSource(TARGET_CRIT_DEBUFFS)
    AddFilterSource(TARGET_PEN_DEBUFFS)
    AddFilterSource(TARGET_FON_STATUS_EFFECTS)
end

-- Mapping des polices Gamepad & Natives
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
    "Gamepad Medium", "Gamepad Bold", "Medium (Default)", "Bold", "Antique", "Stone Tablet", "Chat Font"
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
local dualDisplayChoices = { "Both", "Highest Only", "Lowest Only" }
local damageDisplayChoices = { "Both", "Highest Only" }
local penDisplayChoices = { "Both", "Highest Only" }
local layoutChoices = { "Horizontal", "Vertical" }

-- Valeurs par défaut sauvegardées
local defaults = {
    general = {
        animDuration = 200,
        combatOnly = false,
        hideWhenDead = false,
        targetGraceDelay = 500,
    },
    trackers = {
        resistances = {
            enabled = "Yes",
            x = -540, y = 260, width = 220, height = 46,
            bgOpacity = 0.9,
            showTitle = true, titleText = "RESISTANCES",
            displayMode = "Both", layout = "Horizontal",
            borderPosition = "Left",
            borderColor = { r = 0.75, g = 0.75, b = 0.85, a = 1 },
            font = "Gamepad Bold", fontSize = 17, fontStyle = "Outline",
            textColor = { r = 1, g = 1, b = 1, a = 1 },
        },
        damage = {
            enabled = "Yes",
            x = -540, y = 315, width = 220, height = 46,
            bgOpacity = 0.9,
            showTitle = true, titleText = "DAMAGE",
            displayMode = "Highest Only", layout = "Horizontal",
            borderPosition = "Left",
            borderColor = { r = 0.95, g = 0.45, b = 0.15, a = 1 },
            font = "Gamepad Bold", fontSize = 18, fontStyle = "Outline",
            textColor = { r = 1, g = 1, b = 1, a = 1 },
        },
        critical = {
            enabled = "Yes",
            x = -540, y = 370, width = 220, height = 46,
            bgOpacity = 0.9,
            showTitle = true, titleText = "CRIT CHANCE / DMG",
            layout = "Horizontal",
            borderPosition = "Left",
            borderColor = { r = 0.95, g = 0.80, b = 0.15, a = 1 },
            font = "Gamepad Bold", fontSize = 17, fontStyle = "Outline",
            textColor = { r = 1, g = 1, b = 1, a = 1 },
        },
        critResist = {
            enabled = "Yes",
            x = 540, y = 260, width = 220, height = 46,
            bgOpacity = 0.9,
            showTitle = true, titleText = "CRIT RESISTANCE",
            layout = "Horizontal",
            borderPosition = "Left",
            borderColor = { r = 0.65, g = 0.35, b = 0.95, a = 1 },
            font = "Gamepad Bold", fontSize = 17, fontStyle = "Outline",
            textColor = { r = 1, g = 1, b = 1, a = 1 },
        },
        penetration = {
            enabled = "Yes",
            x = 540, y = 315, width = 220, height = 46,
            bgOpacity = 0.9,
            showTitle = true, titleText = "PENETRATION",
            displayMode = "Highest Only", layout = "Horizontal",
            borderPosition = "Left",
            borderColor = { r = 0.90, g = 0.20, b = 0.25, a = 1 },
            font = "Gamepad Bold", fontSize = 18, fontStyle = "Outline",
            textColor = { r = 1, g = 1, b = 1, a = 1 },
        },
        recoveries = {
            enabled = "Yes",
            x = 540, y = 370, width = 260, height = 46,
            bgOpacity = 0.9,
            showTitle = true, titleText = "RECOVERIES",
            layout = "Horizontal",
            borderPosition = "Left",
            borderColor = { r = 0.25, g = 0.80, b = 0.70, a = 1 },
            font = "Gamepad Bold", fontSize = 16, fontStyle = "Outline",
            textColor = { r = 1, g = 1, b = 1, a = 1 },
            healthColor = { r = 0.95, g = 0.30, b = 0.30, a = 1 },
            magickaColor = { r = 0.25, g = 0.55, b = 1.00, a = 1 },
            staminaColor = { r = 0.25, g = 0.85, b = 0.35, a = 1 },
        },
    },
}

-- Déclarations anticipées
local AnimationTick
local RefreshVisibilityAndLoopState

-- Utilitaires sans allocation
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

-- ============================================================================
-- SYSTÈME D'ANIMATION DES VALEURS (Pré-alloué, allocations réduites au minimum)
-- ============================================================================

local function FormatAnimDisplay(slot, numericVal)
    if slot.isFloat then
        return string_format("%s%.1f%s", slot.prefix, numericVal, slot.suffix)
    end
    local rounded = (numericVal >= 0) and math_floor(numericVal + 0.5) or math_floor(numericVal - 0.5)
    return string_format("%s%d%s", slot.prefix, rounded, slot.suffix)
end

local function GetDisplayKey(slot, numericVal)
    if slot.isFloat then
        return math_floor(numericVal * 10 + 0.5)
    end
    return (numericVal >= 0) and math_floor(numericVal + 0.5) or math_floor(numericVal - 0.5)
end

local function ApplySlotTextImmediate(slot, value)
    local key = GetDisplayKey(slot, value)
    if slot.lastDisplayKey ~= key or slot.lastPrefix ~= slot.prefix or slot.lastSuffix ~= slot.suffix then
        slot.lastDisplayKey = key
        slot.lastPrefix = slot.prefix
        slot.lastSuffix = slot.suffix
        slot.label:SetText(FormatAnimDisplay(slot, value))
    end
end

local function StopAnimationLoop(cancelPending)
    if TrueStatsDisplayer.animLoopActive then
        TrueStatsDisplayer.animLoopActive = false
        EVENT_MANAGER:UnregisterForUpdate(ANIM_LOOP_NAME)
    end
    if cancelPending then
        local slots = TrueStatsDisplayer.animSlots
        for i = 1, #slots do
            local slot = slots[i]
            if slot.animating then
                slot.animating = false
                slot.currentVal = slot.targetVal
            end
        end
    end
end

local function EnsureAnimationLoopRunning()
    if not TrueStatsDisplayer.animLoopActive then
        TrueStatsDisplayer.animLoopActive = true
        EVENT_MANAGER:RegisterForUpdate(ANIM_LOOP_NAME, TrueStatsDisplayer.animInterval, AnimationTick)
    end
end

AnimationTick = function()
    local now = GetFrameTimeMilliseconds()
    local anyActive = false
    local slots = TrueStatsDisplayer.animSlots

    for i = 1, #slots do
        local slot = slots[i]
        if slot.animating then
            local elapsed = now - slot.startTime
            local duration = slot.duration

            if duration <= 0 or elapsed >= duration then
                slot.currentVal = slot.targetVal
                slot.animating = false
                ApplySlotTextImmediate(slot, slot.targetVal)
            else
                -- Ease-out quadratique : départ dynamique et arrivée nette
                local t = elapsed / duration
                local eased = 1 - ((1 - t) * (1 - t))
                local interp = slot.startVal + ((slot.targetVal - slot.startVal) * eased)
                slot.currentVal = interp
                ApplySlotTextImmediate(slot, interp)
                anyActive = true
            end
        end
    end

    if not anyActive then
        StopAnimationLoop(false)
    end
end

local function SetSlotAnimatedValue(slot, newValue, prefix, suffix, isFloat, skipAnimation)
    if not slot or not slot.label then return end
    prefix = prefix or ""
    suffix = suffix or ""
    isFloat = isFloat or false

    slot.prefix = prefix
    slot.suffix = suffix
    slot.isFloat = isFloat

    local duration = TrueStatsDisplayer.savedVars.general.animDuration or 200
    local newKey = GetDisplayKey(slot, newValue)

    if skipAnimation or duration <= 0 or not slot.hasInitialValue then
        slot.hasInitialValue = true
        slot.animating = false
        slot.currentVal = newValue
        slot.targetVal = newValue
        ApplySlotTextImmediate(slot, newValue)
        return
    end

    -- Si la valeur affichée ne change pas, on met éventuellement à jour préfixe/suffixe sans animer
    if GetDisplayKey(slot, slot.targetVal) == newKey then
        if not slot.animating and (slot.lastPrefix ~= prefix or slot.lastSuffix ~= suffix) then
            ApplySlotTextImmediate(slot, slot.currentVal)
        end
        return
    end

    -- Si la nouvelle cible correspond déjà à la valeur affichée actuelle, inutile de lancer une animation
    if GetDisplayKey(slot, slot.currentVal) == newKey then
        slot.animating = false
        slot.currentVal = newValue
        slot.targetVal = newValue
        ApplySlotTextImmediate(slot, newValue)
        return
    end

    slot.startVal = slot.currentVal
    slot.targetVal = newValue
    slot.startTime = GetFrameTimeMilliseconds()
    slot.duration = duration
    slot.animating = true
    EnsureAnimationLoopRunning()
end

local function CreateAnimSlot(label)
    local slot = {
        label = label,
        currentVal = 0,
        startVal = 0,
        targetVal = 0,
        startTime = 0,
        duration = 200,
        animating = false,
        hasInitialValue = false,
        isFloat = false,
        prefix = "",
        suffix = "",
        lastPrefix = "",
        lastSuffix = "",
        lastDisplayKey = nil,
    }
    TrueStatsDisplayer.animSlots[#TrueStatsDisplayer.animSlots + 1] = slot
    return slot
end

-- ============================================================================
-- CRÉATION ET STYLISATION DES TRACKERS (Pré-alloués au chargement uniquement)
-- ============================================================================

local function CreateTrackerControl(trackerKey, cfg)
    local wm = WINDOW_MANAGER
    local ctrlName = ADDON_NAME .. "_" .. trackerKey

    local container = wm:CreateControl(ctrlName .. "Container", TrueStatsDisplayer.root, CT_CONTROL)
    container:SetDimensions(cfg.width, cfg.height)
    container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)

    -- Cadre noir extérieur de 3 px toujours opaque en 4 segments
    local outerTop = wm:CreateControl(ctrlName .. "OuterTop", container, CT_TEXTURE)
    outerTop:SetAnchor(TOPLEFT, container, TOPLEFT, -BORDER_SIZE, -BORDER_SIZE)
    outerTop:SetAnchor(BOTTOMRIGHT, container, TOPRIGHT, BORDER_SIZE, 0)
    outerTop:SetColor(0, 0, 0, 1)
    outerTop:SetDrawTier(DT_LOW)

    local outerBottom = wm:CreateControl(ctrlName .. "OuterBottom", container, CT_TEXTURE)
    outerBottom:SetAnchor(TOPLEFT, container, BOTTOMLEFT, -BORDER_SIZE, 0)
    outerBottom:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, BORDER_SIZE, BORDER_SIZE)
    outerBottom:SetColor(0, 0, 0, 1)
    outerBottom:SetDrawTier(DT_LOW)

    local outerLeft = wm:CreateControl(ctrlName .. "OuterLeft", container, CT_TEXTURE)
    outerLeft:SetAnchor(TOPLEFT, container, TOPLEFT, -BORDER_SIZE, 0)
    outerLeft:SetAnchor(BOTTOMRIGHT, container, BOTTOMLEFT, 0, 0)
    outerLeft:SetColor(0, 0, 0, 1)
    outerLeft:SetDrawTier(DT_LOW)

    local outerRight = wm:CreateControl(ctrlName .. "OuterRight", container, CT_TEXTURE)
    outerRight:SetAnchor(TOPLEFT, container, TOPRIGHT, 0, 0)
    outerRight:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, BORDER_SIZE, 0)
    outerRight:SetColor(0, 0, 0, 1)
    outerRight:SetDrawTier(DT_LOW)

    local bg = wm:CreateControl(ctrlName .. "BG", container, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetDrawTier(DT_LOW)

    -- Deux textures de bordure colorée pour supporter les paires (Left & Right / Bottom & Top)
    local borderBarA = wm:CreateControl(ctrlName .. "BorderBarA", container, CT_TEXTURE)
    borderBarA:SetDrawTier(DT_MEDIUM)

    local borderBarB = wm:CreateControl(ctrlName .. "BorderBarB", container, CT_TEXTURE)
    borderBarB:SetDrawTier(DT_MEDIUM)

    local titleLabel = wm:CreateControl(ctrlName .. "Title", container, CT_LABEL)
    titleLabel:SetDrawLayer(DL_OVERLAY)
    titleLabel:SetDrawTier(DT_HIGH)
    titleLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    local contentArea = wm:CreateControl(ctrlName .. "Content", container, CT_CONTROL)
    contentArea:SetDrawTier(DT_HIGH)

    -- 3 labels maximum pré-alloués par tracker (suffisant pour Recoveries H/M/S)
    local valLabels = {}
    local slots = {}
    for i = 1, 3 do
        local lbl = wm:CreateControl(ctrlName .. "Val" .. i, contentArea, CT_LABEL)
        lbl:SetDrawLayer(DL_OVERLAY)
        lbl:SetDrawTier(DT_HIGH)
        lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        valLabels[i] = lbl
        slots[i] = CreateAnimSlot(lbl)
    end

    return {
        container = container,
        bg = bg,
        borderBarA = borderBarA,
        borderBarB = borderBarB,
        titleLabel = titleLabel,
        contentArea = contentArea,
        valLabels = valLabels,
        slots = slots,
    }
end

local function LayoutTrackerLabels(ui, cfg, activeCount, contentW, contentH)
    local isVertical = (cfg.layout == "Vertical")
    for i = 1, 3 do
        local lbl = ui.valLabels[i]
        lbl:ClearAnchors()
        if i > activeCount then
            SetHiddenIfChanged(lbl, true)
        else
            SetHiddenIfChanged(lbl, false)
            if activeCount == 1 then
                lbl:SetAnchorFill(ui.contentArea)
            elseif isVertical then
                -- Espacement minimal entre chaque ligne pour éviter toute superposition
                local slotH = (contentH - ((activeCount - 1) * VERTICAL_LINE_GAP)) / activeCount
                local offsetY = (i - 1) * (slotH + VERTICAL_LINE_GAP)
                lbl:SetAnchor(TOPLEFT, ui.contentArea, TOPLEFT, 0, offsetY)
                lbl:SetAnchor(TOPRIGHT, ui.contentArea, TOPRIGHT, 0, offsetY)
                lbl:SetHeight(slotH)
            else
                local w = contentW / activeCount
                lbl:SetAnchor(TOPLEFT, ui.contentArea, TOPLEFT, (i - 1) * w, 0)
                lbl:SetAnchor(BOTTOMLEFT, ui.contentArea, BOTTOMLEFT, (i - 1) * w, 0)
                lbl:SetWidth(w)
            end
        end
    end
end

local function GetActiveValueCountForTracker(trackerKey, cfg)
    if trackerKey == "resistances" or trackerKey == "damage" or trackerKey == "penetration" then
        return (cfg.displayMode == "Both") and 2 or 1
    elseif trackerKey == "critical" or trackerKey == "critResist" then
        return 2
    elseif trackerKey == "recoveries" then
        return 3
    end
    return 1
end

local function RefreshTrackerFlags()
    local cfgRoot = TrueStatsDisplayer.savedVars.trackers
    local anyEnabled = false

    for i = 1, #TRACKER_KEYS do
        local cfg = cfgRoot[TRACKER_KEYS[i]]
        if cfg and cfg.enabled ~= "No" then
            anyEnabled = true
            break
        end
    end

    TrueStatsDisplayer.anyTrackerEnabled = anyEnabled
    TrueStatsDisplayer.needsTargetScan = (cfgRoot.critical and cfgRoot.critical.enabled ~= "No")
        or (cfgRoot.penetration and cfgRoot.penetration.enabled ~= "No")
end

local function ApplyTrackerVisuals(trackerKey, skipVisibilityRefresh)
    local ui = TrueStatsDisplayer.trackers[trackerKey]
    local cfg = TrueStatsDisplayer.savedVars.trackers[trackerKey]
    if not ui or not cfg then return end

    if cfg.enabled == "No" then
        SetHiddenIfChanged(ui.container, true)
        if not skipVisibilityRefresh then
            RefreshTrackerFlags()
            RefreshVisibilityAndLoopState(false)
        end
        return
    end

    -- Opacité appliquée uniquement sur le fond (le cadre noir extérieur reste toujours opaque)
    local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.9
    ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
    SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

    -- Bordure colorée (marges réduites au minimum pour permettre des boîtes serrées)
    local br, bg, bb, ba = GetRGBA(cfg.borderColor, 1, 1, 1, 1)
    ui.borderBarA:SetColor(br, bg, bb, ba)
    ui.borderBarB:SetColor(br, bg, bb, ba)
    ui.borderBarA:ClearAnchors()
    ui.borderBarB:ClearAnchors()

    local borderPos = cfg.borderPosition or "Left"
    local padL, padR, padT, padB = 1, 1, 0, 0

    if borderPos == "Hidden" then
        SetHiddenIfChanged(ui.borderBarA, true)
        SetHiddenIfChanged(ui.borderBarB, true)
    elseif borderPos == "Left" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetWidth(3)
        padL = 4
    elseif borderPos == "Right" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarA:SetWidth(3)
        padR = 4
    elseif borderPos == "Left & Right" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, false)
        ui.borderBarA:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetWidth(3)
        ui.borderBarB:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarB:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarB:SetWidth(3)
        padL = 4
        padR = 4
    elseif borderPos == "Bottom" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarA:SetHeight(3)
        padB = 3
    elseif borderPos == "Top" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, true)
        ui.borderBarA:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarA:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarA:SetHeight(3)
        padT = 3
    elseif borderPos == "Bottom & Top" then
        SetHiddenIfChanged(ui.borderBarA, false)
        SetHiddenIfChanged(ui.borderBarB, false)
        ui.borderBarA:SetAnchor(BOTTOMLEFT, ui.container, BOTTOMLEFT, 0, 0)
        ui.borderBarA:SetAnchor(BOTTOMRIGHT, ui.container, BOTTOMRIGHT, 0, 0)
        ui.borderBarA:SetHeight(3)
        ui.borderBarB:SetAnchor(TOPLEFT, ui.container, TOPLEFT, 0, 0)
        ui.borderBarB:SetAnchor(TOPRIGHT, ui.container, TOPRIGHT, 0, 0)
        ui.borderBarB:SetHeight(3)
        padB = 3
        padT = 3
    end

    -- Hauteur libre en mode Horizontal ; hauteur minimale appliquée uniquement en mode Vertical multi-valeurs
    local valFontSize = cfg.fontSize or 17
    local titleFontSize = math_max(10, valFontSize - 5)
    local titleH = titleFontSize + 1
    local titleReservedH = cfg.showTitle and (titleH + TITLE_BOTTOM_GAP) or 0

    local activeCount = GetActiveValueCountForTracker(trackerKey, cfg)
    local effectiveHeight = cfg.height
    if cfg.layout == "Vertical" and activeCount > 1 then
        local lineH = valFontSize + 1
        local minContentH = (activeCount * lineH) + ((activeCount - 1) * VERTICAL_LINE_GAP)
        effectiveHeight = math_max(cfg.height, padT + padB + titleReservedH + minContentH)
    end

    ui.container:ClearAnchors()
    ui.container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)
    ui.container:SetDimensions(cfg.width, effectiveHeight)

    -- Titre du panneau
    local titleFont = BuildFontString(cfg.font, titleFontSize, cfg.fontStyle)
    ui.titleLabel:SetFont(titleFont)
    ui.titleLabel:SetColor(br, bg, bb, 0.95)
    ui.titleLabel:SetText(cfg.titleText or "")

    ui.contentArea:ClearAnchors()
    if cfg.showTitle then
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

    -- Police et couleur des valeurs
    local valFont = BuildFontString(cfg.font, valFontSize, cfg.fontStyle)
    local tr, tg, tb, ta = GetRGBA(cfg.textColor, 1, 1, 1, 1)

    for i = 1, 3 do
        local lbl = ui.valLabels[i]
        lbl:SetFont(valFont)
        if trackerKey == "recoveries" then
            if i == 1 then
                local hr, hg, hb, ha = GetRGBA(cfg.healthColor, 0.95, 0.30, 0.30, 1)
                lbl:SetColor(hr, hg, hb, ha)
            elseif i == 2 then
                local mr, mg, mb, ma = GetRGBA(cfg.magickaColor, 0.25, 0.55, 1.00, 1)
                lbl:SetColor(mr, mg, mb, ma)
            else
                local sr, sg, sb, sa = GetRGBA(cfg.staminaColor, 0.25, 0.85, 0.35, 1)
                lbl:SetColor(sr, sg, sb, sa)
            end
        else
            lbl:SetColor(tr, tg, tb, ta)
        end
        ui.slots[i].lastDisplayKey = nil
    end

    local contentW = math_max(10, cfg.width - padL - padR)
    local contentH = math_max(10, effectiveHeight - padT - padB - titleReservedH)
    LayoutTrackerLabels(ui, cfg, activeCount, contentW, contentH)

    if not skipVisibilityRefresh then
        RefreshTrackerFlags()
        RefreshVisibilityAndLoopState(false)
    end
end

-- ============================================================================
-- LECTURE DES STATS, CHAMPION POINTS & DÉBUFFS CIBLE (SUR ÉVÉNEMENTS FILTRÉS)
-- ============================================================================

local function RefreshEquippedChampionPoints()
    local backstabber = false
    local fon = false

    for disciplineIndex = 1, 12 do
        local championSkillId = GetSlotBoundId(disciplineIndex, HOTBAR_CATEGORY_CHAMPION)
        if championSkillId == 31 then
            backstabber = true
        elseif championSkillId == 276 then
            fon = true
        end
    end

    if TrueStatsDisplayer.cpForceOfNature ~= fon then
        TrueStatsDisplayer.targetBuffsDirty = true
    end

    TrueStatsDisplayer.cpBackstabber = backstabber
    TrueStatsDisplayer.cpForceOfNature = fon
    TrueStatsDisplayer.lastCpCheckTime = GetFrameTimeMilliseconds()
end

local function ClearTargetDebuffCache()
    TrueStatsDisplayer.cachedTargetCritMod = 0
    TrueStatsDisplayer.cachedTargetPenMod = 0
    TrueStatsDisplayer.cachedFonPenMod = 0
    TrueStatsDisplayer.hasCachedTargetMods = false
end

-- Scan des débuffs de la cible déclenché uniquement quand nécessaire (dirty flag)
local function ScanTargetDynamics(nowMs)
    if not TrueStatsDisplayer.needsTargetScan then
        if TrueStatsDisplayer.hasCachedTargetMods then
            ClearTargetDebuffCache()
        end
        TrueStatsDisplayer.targetBuffsDirty = false
        return
    end

    local hasAttackableTarget = DoesUnitExist("reticleover") and IsUnitAttackable("reticleover")
    if hasAttackableTarget then
        local isEnemyNPC = not IsUnitPlayer("reticleover")
        local checkFoN = TrueStatsDisplayer.cpForceOfNature
        local critMod = 0
        local penMod = 0
        local fonMod = 0

        -- Ne boucle sur GetUnitBuffInfo que si au moins un débuff suivi peut s'appliquer
        if isEnemyNPC or checkFoN then
            local numBuffs = GetNumBuffs("reticleover")
            for i = 1, numBuffs do
                local _, _, _, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("reticleover", i)
                if abilityId then
                    if isEnemyNPC then
                        local cVal = TARGET_CRIT_DEBUFFS[abilityId]
                        if cVal then critMod = critMod + cVal end

                        local pVal = TARGET_PEN_DEBUFFS[abilityId]
                        if pVal then penMod = penMod + pVal end
                    end
                    if checkFoN then
                        local fVal = TARGET_FON_STATUS_EFFECTS[abilityId]
                        if fVal then fonMod = fonMod + fVal end
                    end
                end
            end
        end

        TrueStatsDisplayer.cachedTargetCritMod = critMod
        TrueStatsDisplayer.cachedTargetPenMod = penMod
        TrueStatsDisplayer.cachedFonPenMod = fonMod
        TrueStatsDisplayer.hasCachedTargetMods = (critMod ~= 0 or penMod ~= 0 or fonMod ~= 0)
        TrueStatsDisplayer.lastEnemyTargetTime = nowMs
        TrueStatsDisplayer.targetBuffsDirty = false
    else
        TrueStatsDisplayer.targetBuffsDirty = false
        if TrueStatsDisplayer.hasCachedTargetMods then
            local graceDelay = TrueStatsDisplayer.savedVars.general.targetGraceDelay or 0
            local keepCached = (graceDelay > 0)
                and IsUnitInCombat("player")
                and ((nowMs - TrueStatsDisplayer.lastEnemyTargetTime) <= graceDelay)

            if not keepCached then
                ClearTargetDebuffCache()
            end
        end
    end
end

local function UpdateTrackerValues(skipAnimation)
    local trackers = TrueStatsDisplayer.trackers
    local cfgRoot = TrueStatsDisplayer.savedVars.trackers

    -- 1. Spell and Physical Resistance
    local resCfg = cfgRoot.resistances
    local resUI = trackers.resistances
    if resCfg.enabled ~= "No" then
        SetHiddenIfChanged(resUI.container, false)
        local physRes = GetPlayerStat(STAT_DAMAGE_RESIST_PHYSICAL, STAT_BONUS_OPTION_APPLY_BONUS)
        local spellRes = GetPlayerStat(STAT_DAMAGE_RESIST_MAGIC, STAT_BONUS_OPTION_APPLY_BONUS)

        if resCfg.displayMode == "Both" then
            SetSlotAnimatedValue(resUI.slots[1], physRes, "P ", "", false, skipAnimation)
            SetSlotAnimatedValue(resUI.slots[2], spellRes, "S ", "", false, skipAnimation)
        elseif resCfg.displayMode == "Highest Only" then
            if physRes >= spellRes then
                SetSlotAnimatedValue(resUI.slots[1], physRes, "PR ", "", false, skipAnimation)
            else
                SetSlotAnimatedValue(resUI.slots[1], spellRes, "SR ", "", false, skipAnimation)
            end
        else -- Lowest Only
            if physRes <= spellRes then
                SetSlotAnimatedValue(resUI.slots[1], physRes, "PR ", "", false, skipAnimation)
            else
                SetSlotAnimatedValue(resUI.slots[1], spellRes, "SR ", "", false, skipAnimation)
            end
        end
    else
        SetHiddenIfChanged(resUI.container, true)
    end

    -- 2. Damage (Weapon & Spell)
    local dmgCfg = cfgRoot.damage
    local dmgUI = trackers.damage
    if dmgCfg.enabled ~= "No" then
        SetHiddenIfChanged(dmgUI.container, false)
        local wDmg = GetPlayerStat(STAT_POWER, STAT_BONUS_OPTION_APPLY_BONUS)
        local sDmg = GetPlayerStat(STAT_SPELL_POWER, STAT_BONUS_OPTION_APPLY_BONUS)

        if dmgCfg.displayMode == "Both" then
            SetSlotAnimatedValue(dmgUI.slots[1], wDmg, "W ", "", false, skipAnimation)
            SetSlotAnimatedValue(dmgUI.slots[2], sDmg, "S ", "", false, skipAnimation)
        else
            SetSlotAnimatedValue(dmgUI.slots[1], math_max(wDmg, sDmg), "", "", false, skipAnimation)
        end
    else
        SetHiddenIfChanged(dmgUI.container, true)
    end

    -- 3. Critical Chance & Critical Damage
    local critCfg = cfgRoot.critical
    local critUI = trackers.critical
    if critCfg.enabled ~= "No" then
        SetHiddenIfChanged(critUI.container, false)
        local sCrit = GetPlayerStat(STAT_SPELL_CRITICAL, STAT_BONUS_OPTION_APPLY_BONUS)
        local wCrit = GetPlayerStat(STAT_CRITICAL_STRIKE, STAT_BONUS_OPTION_APPLY_BONUS)
        local critChance = math_max(sCrit, wCrit) / CRIT_CHANCE_DIVISOR

        local _, _, advCritDmg = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
        local cpMod = TrueStatsDisplayer.cpBackstabber and 10 or 0
        local critDamage = BASE_CRIT_DAMAGE + (advCritDmg or 0) + cpMod + TrueStatsDisplayer.cachedTargetCritMod

        SetSlotAnimatedValue(critUI.slots[1], critChance, "", "%", true, skipAnimation)
        SetSlotAnimatedValue(critUI.slots[2], critDamage, "", "%", false, skipAnimation)
    else
        SetHiddenIfChanged(critUI.container, true)
    end

    -- 4. Critical Resistance (Valeur et Pourcentage)
    local cresCfg = cfgRoot.critResist
    local cresUI = trackers.critResist
    if cresCfg.enabled ~= "No" then
        SetHiddenIfChanged(cresUI.container, false)
        local critResist = GetPlayerStat(STAT_CRITICAL_RESISTANCE, STAT_BONUS_OPTION_APPLY_BONUS)
        local critResistPct = math_floor(critResist / CRIT_RESIST_DIVISOR)

        SetSlotAnimatedValue(cresUI.slots[1], critResist, "", "", false, skipAnimation)
        SetSlotAnimatedValue(cresUI.slots[2], critResistPct, "", "%", false, skipAnimation)
    else
        SetHiddenIfChanged(cresUI.container, true)
    end

    -- 5. Offensive Penetration (Dynamique avec CP Force of Nature & Débuffs Cible)
    local penCfg = cfgRoot.penetration
    local penUI = trackers.penetration
    if penCfg.enabled ~= "No" then
        SetHiddenIfChanged(penUI.container, false)
        local dynamicPen = TrueStatsDisplayer.cachedTargetPenMod + TrueStatsDisplayer.cachedFonPenMod
        local physPen = GetPlayerStat(STAT_PHYSICAL_PENETRATION, STAT_BONUS_OPTION_APPLY_BONUS) + dynamicPen
        local spellPen = GetPlayerStat(STAT_SPELL_PENETRATION, STAT_BONUS_OPTION_APPLY_BONUS) + dynamicPen

        if penCfg.displayMode == "Both" then
            SetSlotAnimatedValue(penUI.slots[1], physPen, "P ", "", false, skipAnimation)
            SetSlotAnimatedValue(penUI.slots[2], spellPen, "S ", "", false, skipAnimation)
        else
            SetSlotAnimatedValue(penUI.slots[1], math_max(physPen, spellPen), "", "", false, skipAnimation)
        end
    else
        SetHiddenIfChanged(penUI.container, true)
    end

    -- 6. Stats Recoveries (Health, Magicka, Stamina)
    local recCfg = cfgRoot.recoveries
    local recUI = trackers.recoveries
    if recCfg.enabled ~= "No" then
        SetHiddenIfChanged(recUI.container, false)
        local hRec = GetPlayerStat(STAT_HEALTH_REGEN_COMBAT, STAT_BONUS_OPTION_APPLY_BONUS)
        local mRec = GetPlayerStat(STAT_MAGICKA_REGEN_COMBAT, STAT_BONUS_OPTION_APPLY_BONUS)
        local sRec = GetPlayerStat(STAT_STAMINA_REGEN_COMBAT, STAT_BONUS_OPTION_APPLY_BONUS)

        SetSlotAnimatedValue(recUI.slots[1], hRec, "H ", "", false, skipAnimation)
        SetSlotAnimatedValue(recUI.slots[2], mRec, "M ", "", false, skipAnimation)
        SetSlotAnimatedValue(recUI.slots[3], sRec, "S ", "", false, skipAnimation)
    else
        SetHiddenIfChanged(recUI.container, true)
    end
end

-- ============================================================================
-- VISIBILITÉ GAMEPAD, GESTION DYNAMIQUE DES ÉVÉNEMENTS & BOUCLE PRINCIPALE
-- ============================================================================

local function OnTargetEffectChanged()
    TrueStatsDisplayer.targetBuffsDirty = true
end

local function OnReticleTargetChanged()
    TrueStatsDisplayer.targetBuffsDirty = true
end

-- Active ou désactive l'écoute des événements cible (filtrés côté C++ par abilityId + reticleover)
local function SetTargetEventListening(shouldListen)
    if TrueStatsDisplayer.targetEventsActive == shouldListen then return end
    TrueStatsDisplayer.targetEventsActive = shouldListen

    if shouldListen then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RETICLE_TARGET_CHANGED, OnReticleTargetChanged)
        for i = 1, #TRACKED_EFFECT_FILTERS do
            local f = TRACKED_EFFECT_FILTERS[i]
            EVENT_MANAGER:RegisterForEvent(f.eventName, EVENT_EFFECT_CHANGED, OnTargetEffectChanged)
            EVENT_MANAGER:AddFilterForEvent(f.eventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
            EVENT_MANAGER:AddFilterForEvent(f.eventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, f.abilityId)
        end
        TrueStatsDisplayer.targetBuffsDirty = true
    else
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_RETICLE_TARGET_CHANGED)
        for i = 1, #TRACKED_EFFECT_FILTERS do
            EVENT_MANAGER:UnregisterForEvent(TRACKED_EFFECT_FILTERS[i].eventName, EVENT_EFFECT_CHANGED)
        end
        TrueStatsDisplayer.targetBuffsDirty = false
        ClearTargetDebuffCache()
    end
end

local function ShouldHideAllUI()
    if not TrueStatsDisplayer.anyTrackerEnabled then return true end
    if TrueStatsDisplayer.previewMode then return false end
    if IsReticleHidden() then return true end

    local gen = TrueStatsDisplayer.savedVars.general
    if gen.hideWhenDead and IsUnitDead("player") then return true end
    if gen.combatOnly and not IsUnitInCombat("player") then return true end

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

local function RunUpdateStep(forceImmediate)
    local nowMs = GetFrameTimeMilliseconds()
    if (nowMs - TrueStatsDisplayer.lastCpCheckTime) >= TrueStatsDisplayer.cpCheckInterval then
        RefreshEquippedChampionPoints()
    end

    -- Scan des débuffs cible uniquement si dirty ou si un cache en graceDelay doit expirer
    if TrueStatsDisplayer.targetBuffsDirty
        or (TrueStatsDisplayer.hasCachedTargetMods and (not DoesUnitExist("reticleover") or not IsUnitAttackable("reticleover"))) then
        ScanTargetDynamics(nowMs)
    end

    UpdateTrackerValues(forceImmediate == true)
end

local function OnMainLoopTick()
    if ShouldHideAllUI() then
        RefreshVisibilityAndLoopState(false)
        return
    end
    RunUpdateStep(false)
end

RefreshVisibilityAndLoopState = function(forceImmediate)
    local hideUI = ShouldHideAllUI()
    SetHiddenIfChanged(TrueStatsDisplayer.root, hideUI)

    if hideUI then
        if TrueStatsDisplayer.mainLoopActive then
            TrueStatsDisplayer.mainLoopActive = false
            EVENT_MANAGER:UnregisterForUpdate(MAIN_LOOP_NAME)
        end
        StopAnimationLoop(true)
        SetTargetEventListening(false)
        return
    end

    SetTargetEventListening(TrueStatsDisplayer.needsTargetScan)

    if not TrueStatsDisplayer.mainLoopActive then
        TrueStatsDisplayer.mainLoopActive = true
        EVENT_MANAGER:RegisterForUpdate(MAIN_LOOP_NAME, TrueStatsDisplayer.updateInterval, OnMainLoopTick)
    end

    RunUpdateStep(forceImmediate == true)
end

-- ============================================================================
-- MENU DE CONFIGURATION LIBADDONMENU-2.0
-- ============================================================================

local function BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    LAM:RegisterAddonPanel("TrueStatsDisplayerOptions", {
        type = "panel",
        name = "True Stats Displayer",
        displayName = "|cff5900True Stats Displayer|r",
        author = "|cff5900To|cb16754ud|c6374a8id|c1581fcef|r",
        version = TrueStatsDisplayer.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local function CreateTrackerSubmenu(title, trackerKey, modeChoices, hasLayoutOption, isRecoveries)
        local controls = {
            {
                type = "dropdown", name = "Active", tooltip = "Enable or disable this stats tracker.",
                choices = { "Yes", "No" },
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].enabled or "Yes" end,
                setFunc = function(v)
                    TrueStatsDisplayer.savedVars.trackers[trackerKey].enabled = v
                    ApplyTrackerVisuals(trackerKey, false)
                    if TrueStatsDisplayer.mainLoopActive then
                        UpdateTrackerValues(true)
                    end
                end,
            },
            {
                type = "slider", name = "Position X", min = -1500, max = 1500, step = 5,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].x end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].x = v; ApplyTrackerVisuals(trackerKey, true) end,
            },
            {
                type = "slider", name = "Position Y", min = -1000, max = 1000, step = 5,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].y end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].y = v; ApplyTrackerVisuals(trackerKey, true) end,
            },
            {
                type = "slider", name = "Width", min = 50, max = 600, step = 2,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].width end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].width = v; ApplyTrackerVisuals(trackerKey, true) end,
            },
            {
                type = "slider", name = "Height",
                tooltip = "In Vertical layout with multiple values, minimum height adapts automatically to prevent text overlap.",
                min = 16, max = 250, step = 2,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].height end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].height = v; ApplyTrackerVisuals(trackerKey, true) end,
            },
            {
                type = "slider", name = "Background Opacity",
                tooltip = "Adjusts the background opacity inside the frame (0.0 = transparent, 1.0 = 100%).",
                min = 0, max = 1, step = 0.1, decimals = 1,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].bgOpacity or 0.9 end,
                setFunc = function(v)
                    TrueStatsDisplayer.savedVars.trackers[trackerKey].bgOpacity = math_floor(v * 10 + 0.5) / 10
                    ApplyTrackerVisuals(trackerKey, true)
                end,
            },
            {
                type = "checkbox", name = "Show Title",
                tooltip = "Displays the header title inside the tracker box.",
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].showTitle end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].showTitle = v; ApplyTrackerVisuals(trackerKey, true) end,
            },
            {
                type = "dropdown", name = "Border Position", choices = borderPositionChoices,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].borderPosition or "Left" end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].borderPosition = v; ApplyTrackerVisuals(trackerKey, true) end,
            },
            {
                type = "colorpicker", name = "Border & Title Color",
                getFunc = function() return GetRGBA(TrueStatsDisplayer.savedVars.trackers[trackerKey].borderColor, 1, 1, 1, 1) end,
                setFunc = function(r, g, b, a)
                    SetColorInPlace(TrueStatsDisplayer.savedVars.trackers[trackerKey], "borderColor", r, g, b, a)
                    ApplyTrackerVisuals(trackerKey, true)
                end,
            },
        }

        if modeChoices then
            controls[#controls + 1] = {
                type = "dropdown", name = "Display Mode", choices = modeChoices,
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].displayMode end,
                setFunc = function(v)
                    TrueStatsDisplayer.savedVars.trackers[trackerKey].displayMode = v
                    ApplyTrackerVisuals(trackerKey, true)
                    if TrueStatsDisplayer.mainLoopActive then
                        UpdateTrackerValues(true)
                    end
                end,
            }
        end

        if hasLayoutOption then
            controls[#controls + 1] = {
                type = "dropdown", name = "Values Layout", choices = layoutChoices,
                tooltip = "Arrange multiple values side by side or stacked vertically.",
                getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].layout or "Horizontal" end,
                setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].layout = v; ApplyTrackerVisuals(trackerKey, true) end,
            }
        end

        controls[#controls + 1] = {
            type = "dropdown", name = "Font Family", choices = fontChoices,
            getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].font end,
            setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].font = v; ApplyTrackerVisuals(trackerKey, true) end,
        }
        controls[#controls + 1] = {
            type = "dropdown", name = "Font Outline / Shadow Style", choices = availableStyleChoices,
            getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].fontStyle end,
            setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].fontStyle = v; ApplyTrackerVisuals(trackerKey, true) end,
        }
        controls[#controls + 1] = {
            type = "slider", name = "Font Size", min = 10, max = 40, step = 1,
            getFunc = function() return TrueStatsDisplayer.savedVars.trackers[trackerKey].fontSize end,
            setFunc = function(v) TrueStatsDisplayer.savedVars.trackers[trackerKey].fontSize = v; ApplyTrackerVisuals(trackerKey, true) end,
        }

        if isRecoveries then
            controls[#controls + 1] = {
                type = "colorpicker", name = "Health Recovery Color",
                getFunc = function() return GetRGBA(TrueStatsDisplayer.savedVars.trackers.recoveries.healthColor, 0.95, 0.30, 0.30, 1) end,
                setFunc = function(r, g, b, a)
                    SetColorInPlace(TrueStatsDisplayer.savedVars.trackers.recoveries, "healthColor", r, g, b, a)
                    ApplyTrackerVisuals("recoveries", true)
                end,
            }
            controls[#controls + 1] = {
                type = "colorpicker", name = "Magicka Recovery Color",
                getFunc = function() return GetRGBA(TrueStatsDisplayer.savedVars.trackers.recoveries.magickaColor, 0.25, 0.55, 1.00, 1) end,
                setFunc = function(r, g, b, a)
                    SetColorInPlace(TrueStatsDisplayer.savedVars.trackers.recoveries, "magickaColor", r, g, b, a)
                    ApplyTrackerVisuals("recoveries", true)
                end,
            }
            controls[#controls + 1] = {
                type = "colorpicker", name = "Stamina Recovery Color",
                getFunc = function() return GetRGBA(TrueStatsDisplayer.savedVars.trackers.recoveries.staminaColor, 0.25, 0.85, 0.35, 1) end,
                setFunc = function(r, g, b, a)
                    SetColorInPlace(TrueStatsDisplayer.savedVars.trackers.recoveries, "staminaColor", r, g, b, a)
                    ApplyTrackerVisuals("recoveries", true)
                end,
            }
        else
            controls[#controls + 1] = {
                type = "colorpicker", name = "Font Color",
                getFunc = function() return GetRGBA(TrueStatsDisplayer.savedVars.trackers[trackerKey].textColor, 1, 1, 1, 1) end,
                setFunc = function(r, g, b, a)
                    SetColorInPlace(TrueStatsDisplayer.savedVars.trackers[trackerKey], "textColor", r, g, b, a)
                    ApplyTrackerVisuals(trackerKey, true)
                end,
            }
        end

        return { type = "submenu", name = title, controls = controls }
    end

    local options = {
        {
            type = "checkbox",
            name = "|c00FF00Preview Mode (Adjust Positions)|r",
            tooltip = "Forces all enabled stats trackers to show on screen while adjusting positions in settings.",
            getFunc = function() return TrueStatsDisplayer.previewMode end,
            setFunc = function(v)
                TrueStatsDisplayer.previewMode = v
                RefreshVisibilityAndLoopState(true)
            end,
        },
        {
            type = "submenu",
            name = "General & Animation Settings",
            controls = {
                {
                    type = "slider", name = "Number Scroll Duration (ms)", min = 0, max = 500, step = 25,
                    tooltip = "Duration of the rolling number transition when stats change (0 = instant).",
                    getFunc = function() return TrueStatsDisplayer.savedVars.general.animDuration end,
                    setFunc = function(v) TrueStatsDisplayer.savedVars.general.animDuration = v end,
                },
                {
                    type = "slider", name = "Target Loss Grace Delay (ms)", min = 0, max = 1500, step = 100,
                    tooltip = "Keeps target penetration/crit debuffs briefly in combat if your reticle slips off the target.",
                    getFunc = function() return TrueStatsDisplayer.savedVars.general.targetGraceDelay end,
                    setFunc = function(v) TrueStatsDisplayer.savedVars.general.targetGraceDelay = v end,
                },
                {
                    type = "checkbox", name = "Only Show In Combat",
                    getFunc = function() return TrueStatsDisplayer.savedVars.general.combatOnly end,
                    setFunc = function(v) TrueStatsDisplayer.savedVars.general.combatOnly = v; RefreshVisibilityAndLoopState(true) end,
                },
                {
                    type = "checkbox", name = "Hide When Dead",
                    getFunc = function() return TrueStatsDisplayer.savedVars.general.hideWhenDead end,
                    setFunc = function(v) TrueStatsDisplayer.savedVars.general.hideWhenDead = v; RefreshVisibilityAndLoopState(true) end,
                },
            },
        },
        CreateTrackerSubmenu("Spell & Physical Resistance", "resistances", dualDisplayChoices, true, false),
        CreateTrackerSubmenu("Weapon & Spell Damage", "damage", damageDisplayChoices, true, false),
        CreateTrackerSubmenu("Critical Chance & Damage", "critical", nil, true, false),
        CreateTrackerSubmenu("Critical Resistance", "critResist", nil, true, false),
        CreateTrackerSubmenu("Offensive Penetration", "penetration", penDisplayChoices, true, false),
        CreateTrackerSubmenu("Stats Recoveries", "recoveries", nil, true, true),
    }

    LAM:RegisterOptionControls("TrueStatsDisplayerOptions", options)
end

-- ============================================================================
-- ÉVÉNEMENTS, SCÈNES GAMEPAD ET INITIALISATION
-- ============================================================================

local function MigrateSavedVars()
    for i = 1, #TRACKER_KEYS do
        local cfg = TrueStatsDisplayer.savedVars.trackers[TRACKER_KEYS[i]]
        if cfg then
            if cfg.accentPosition and not cfg.borderPosition then
                cfg.borderPosition = cfg.accentPosition
                cfg.accentPosition = nil
            end
            if cfg.accentColor and not cfg.borderColor then
                cfg.borderColor = cfg.accentColor
                cfg.accentColor = nil
            end
        end
    end
end

local function OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING or newState == SCENE_SHOWN then
        RefreshVisibilityAndLoopState(true)
    elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        RefreshVisibilityAndLoopState(false)
    end
end

-- Récupère les scènes HUD/Gamepad de façon sûre via SCENE_MANAGER:GetScene
local function HookHudScenes()
    if not SCENE_MANAGER then return end
    for i = 1, #HUD_SCENE_NAMES do
        local sceneName = HUD_SCENE_NAMES[i]
        if not TrueStatsDisplayer.hookedScenes[sceneName] then
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:RegisterCallback("StateChange", OnSceneStateChange)
                TrueStatsDisplayer.hookedScenes[sceneName] = true
            end
        end
    end
end

local function OnPlayerActivated()
    HookHudScenes()
    RefreshEquippedChampionPoints()
    TrueStatsDisplayer.targetBuffsDirty = true
    RefreshVisibilityAndLoopState(true)
end

local function OnWeaponPairChanged()
    if TrueStatsDisplayer.mainLoopActive then
        UpdateTrackerValues(true)
    end
end

local function OnCombatStateChanged(_, inCombat)
    if not inCombat and TrueStatsDisplayer.hasCachedTargetMods and not DoesUnitExist("reticleover") then
        ClearTargetDebuffCache()
    end
    RefreshVisibilityAndLoopState(true)
end

local function OnDeathStateChanged()
    RefreshVisibilityAndLoopState(true)
end

local function OnReticleHiddenUpdate()
    RefreshVisibilityAndLoopState(false)
end

local function OnChampionPurchaseResult()
    RefreshEquippedChampionPoints()
    if TrueStatsDisplayer.mainLoopActive then
        RunUpdateStep(true)
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    TrueStatsDisplayer.savedVars = ZO_SavedVars:NewAccountWide("TrueStatsDisplayerSV", 1, nil, defaults)
    MigrateSavedVars()

    local wm = WINDOW_MANAGER
    TrueStatsDisplayer.root = wm:CreateTopLevelWindow("TrueStatsDisplayerRoot")
    TrueStatsDisplayer.root:SetAnchorFill()
    TrueStatsDisplayer.root:SetMouseEnabled(false)
    TrueStatsDisplayer.root:SetMovable(false)
    TrueStatsDisplayer.root:SetDrawTier(DT_HIGH)

    for i = 1, #TRACKER_KEYS do
        local key = TRACKER_KEYS[i]
        local cfg = TrueStatsDisplayer.savedVars.trackers[key]
        if cfg then
            TrueStatsDisplayer.trackers[key] = CreateTrackerControl(key, cfg)
            ApplyTrackerVisuals(key, true)
        end
    end

    RefreshTrackerFlags()
    HookHudScenes()
    RefreshEquippedChampionPoints()
    BuildSettingsMenu()
    RefreshVisibilityAndLoopState(true)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnWeaponPairChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_DEAD, OnDeathStateChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ALIVE, OnDeathStateChanged)

    if EVENT_RETICLE_HIDDEN_UPDATE then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RETICLE_HIDDEN_UPDATE, OnReticleHiddenUpdate)
    end
    if EVENT_CHAMPION_PURCHASE_RESULT then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CHAMPION_PURCHASE_RESULT, OnChampionPurchaseResult)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)