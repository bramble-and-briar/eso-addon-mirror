-- HotheadsWeaveHelper : aide au weaving (attaque légère -> compétence)

HotheadsWeaveHelper = HotheadsWeaveHelper or {}
local HWH = HotheadsWeaveHelper

HWH.name = "HotheadsWeaveHelper"
HWH.version = "1.1"

---------------------------------------------------------------------------
-- Constantes
---------------------------------------------------------------------------
local BAR_PADDING = 2

local DEFAULT_GCD = 1000          -- durée du GCD en ms
local LINE_WIDTH = 3              -- épaisseur de la ligne repère
local UPDATE_INTERVAL = 10        -- rafraîchissement de la jauge en ms
local FEEDBACK_DURATION = 700     -- durée d'affichage du message en ms

local FIRST_SKILL_SLOT = 3
local LAST_SKILL_SLOT = 8         -- 8 = ultime

local LA_SEQUENCE_BREAK = 1500    -- au-delà de fin du GCD + ce délai, nouvelle séquence
local LA_DEDUPE_MS = 200          -- ignore les événements en double d'une même LA
local CAST_EVENT_WINDOW = 700     -- délai max entre la compétence et son événement de début d'incantation (446 ms observés)

-- Événements d'une attaque légère (observés dans les journaux de diagnostic) :
-- souvent ACTION_RESULT_QUEUED (LA mise en file, proche de l'appui), puis l'événement
-- de dégâts 40 à 430 ms plus tard. Les autres LA n'envoient que l'événement de dégâts.
local LA_START_RESULT = ACTION_RESULT_QUEUED
local LA_DAMAGE_WINDOW = 600      -- dégâts reçus dans ce délai après un début = même LA

local DUMMY_TIMEOUT = 5000        -- mode mannequin : actif tant qu'un mannequin a été frappé dans ce délai
local DUMMY_CHECK_INTERVAL = 500  -- fréquence de vérification du mode mannequin

-- Valeurs par défaut des réglages (modifiables dans le panneau de paramètres)
HWH.DEFAULTS = {
    offsetX = 0,
    offsetY = 150,
    locked = false,
    logToChat = true,             -- copie des messages dans le chat
    showPopup = true,             -- messages au-dessus de la jauge
    showBar = true,               -- jauge du GCD
    combatOnly = true,            -- jauge, messages et son seulement en combat
    lineLead = 100,               -- ligne repère : ms avant la fin de la jauge
    dummyOnly = false,            -- n'afficher la jauge et les messages que sur les mannequins

    -- Jauge
    barWidth = 200,
    barHeight = 15,
    barReverse = false,           -- false = gauche à droite, true = droite à gauche

    -- Fenêtres de timing (ms)
    perfectMax = 250,             -- LA -> compétence : parfait si <= cette valeur
    lateMargin = 200,             -- compétence -> LA : en retard si > fin du GCD + marge
    graceMs = 150,                -- LA reçue jusqu'à ce délai APRÈS la compétence : compte pour elle
                                  -- (appuyée en même temps, son événement arrive après ; 139 ms max observés)

    -- Couleurs des messages { r, g, b }
    colorPerfect = { 0, 1, 0 },
    colorSlow = { 1, 1, 0 },
    colorMissed = { 1, 0, 0 },
    colorLate = { 1, 0.5, 0 },

    -- Signal sonore à la fin de la jauge (clé de la table SOUNDS du jeu)
    soundEnabled = true,
    soundReady = "POSITIVE_CLICK",
}

-- Sons proposés dans les paramètres (clés de la table SOUNDS du jeu ;
-- libellés HOTHEADSWEAVEHELPER_SOUND_* dans les fichiers de langue, clés absentes du jeu ignorées)
HWH.SOUND_OPTIONS = {
    "DEFAULT_CLICK",
    "POSITIVE_CLICK",
    "NEGATIVE_CLICK",
    "GENERAL_ALERT_ERROR",
    "ABILITY_SLOTTED",
    "SKILL_GAINED",
    "BOOK_ACQUIRED",
    "ACHIEVEMENT_AWARDED",
    "CHAMPION_POINTS_COMMITTED",
    "DUEL_START",
    "ENLIGHTENED_STATE_GAINED",
    "TELVAR_GAINED",
    "LOCKPICKING_BREAK",
    "JUSTICE_STATE_CHANGED",
}

-- Textes : identifiants de chaîne HOTHEADSWEAVEHELPER_* créés par lang/en.lua,
-- remplacés par le fichier de la langue du client (lang/$(language).lua).
-- HWH.L.PERFECT renvoie GetString(HOTHEADSWEAVEHELPER_PERFECT).
local STRING_PREFIX = "HOTHEADSWEAVEHELPER_"

HWH.L = setmetatable({}, {
    __index = function(_, key)
        local stringId = _G[STRING_PREFIX .. key]
        return stringId and GetString(stringId) or key
    end,
})

-- Libellé d'un son de la table SOUNDS (la clé elle-même si aucun texte)
function HWH.GetSoundLabel(soundKey)
    local stringId = _G[STRING_PREFIX .. "SOUND_" .. soundKey]
    return stringId and GetString(stringId) or soundKey
end

---------------------------------------------------------------------------
-- État
---------------------------------------------------------------------------
local gcdStartTime = 0
local gcdDuration = DEFAULT_GCD

local lastLightAttackTime = 0
local lightAttackConsumed = true  -- la dernière LA a-t-elle déjà servi à une compétence ?

local lastSkillCastTime = 0
local lateCheckDone = true        -- le retard de la LA suivante a-t-il déjà été évalué ?
local lastSkillName = ""

-- Début d'incantation reçu avant l'événement de la compétence (ordre non garanti)
local pendingCastDuration = 0
local pendingCastTime = 0

local lastLightAttackStartTime = 0  -- LA mise en file dont on attend l'événement de dégâts

-- Compétence lancée sans LA valide : verdict retardé de graceMs (réglage)
local graceSkillName = nil
local graceSkillTime = 0
local graceSkillActive = false    -- l'addon était-il actif au lancement de cette compétence ?
local lastDummyHitTime = -DUMMY_TIMEOUT
local isInCombat = false

local TICK_NAME = HWH.name .. "_Tick"
local HIDE_FEEDBACK_NAME = HWH.name .. "_HideFeedback"
local GRACE_NAME = HWH.name .. "_Grace"
local DUMMY_CHECK_NAME = HWH.name .. "_DummyCheck"

---------------------------------------------------------------------------
-- Interface
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Journal de diagnostic (/hwh debug) : enregistré dans le fichier SavedVariables
-- au /reloadui ou à la déconnexion
---------------------------------------------------------------------------
local DEBUG_MAX_ENTRIES = 5000
local debugLog = nil              -- table du journal en cours, nil = arrêté
local debugStartTime = 0

local function DebugLog(kind, details)
    if not debugLog or #debugLog >= DEBUG_MAX_ENTRIES then return end
    table.insert(debugLog, string.format("%7d %-7s %s", GetGameTimeMilliseconds() - debugStartTime, kind, details or ""))
end

-- Message de l'addon dans le chat (réponses aux commandes et aux réglages seulement)
local function Print(text)
    d("Hothead's Weave Helper: " .. text)
end

HWH.Print = Print

local function SavePosition(control)
    local x, y = control:GetCenter()
    local rootX, rootY = GuiRoot:GetCenter()
    HWH.sv.offsetX = x - rootX
    HWH.sv.offsetY = y - rootY
end

function HWH.ApplyPosition()
    HWH.container:ClearAnchors()
    HWH.container:SetAnchor(CENTER, GuiRoot, CENTER, HWH.sv.offsetX, HWH.sv.offsetY)
end

-- L'addon est actif partout, ou seulement en frappant un mannequin
-- (jauge, messages popup, chat et son suivent tous ces conditions)
function HWH.IsActive()
    local sv = HWH.sv
    if sv.combatOnly and not isInCombat then return false end
    if sv.dummyOnly and GetGameTimeMilliseconds() - lastDummyHitTime >= DUMMY_TIMEOUT then return false end
    return true
end

-- Affiche ou masque la jauge et le popup selon les réglages
-- (tout reste visible si déverrouillé, pour pouvoir déplacer l'ensemble)
function HWH.RefreshVisibility()
    local sv = HWH.sv
    local active = HWH.IsActive()

    -- Mode placement : déverrouillé ET curseur de la souris affiché (scène HUD UI).
    -- En jeu normal, les règles d'affichage s'appliquent même si c'est déverrouillé.
    local positioning = not sv.locked and HUD_UI_SCENE:IsShowing()

    local hideBar = not (positioning or (active and sv.showBar))
    local hidePopup = not (positioning or (active and sv.showPopup))

    HWH.bg:SetHidden(hideBar)
    HWH.bar:SetHidden(hideBar)
    HWH.line:SetHidden(hideBar)
    HWH.feedback:SetHidden(hidePopup)
end

-- Démarre ou arrête la vérification périodique du mode mannequin
function HWH.ApplyActivationMode()
    EVENT_MANAGER:UnregisterForUpdate(DUMMY_CHECK_NAME)
    if HWH.sv.dummyOnly then
        EVENT_MANAGER:RegisterForUpdate(DUMMY_CHECK_NAME, DUMMY_CHECK_INTERVAL, HWH.RefreshVisibility)
    end
    HWH.RefreshVisibility()
end

function HWH.ApplyLock()
    local unlocked = not HWH.sv.locked
    HWH.container:SetMovable(unlocked)
    HWH.container:SetMouseEnabled(unlocked)
    HWH.RefreshVisibility()
end

-- Taille, sens de remplissage et position de la ligne repère
-- Place la ligne repère à lineLead ms avant la fin de la durée en cours
-- (elle se déplace donc selon la compétence : GCD ou temps d'incantation)
function HWH.UpdateLinePosition()
    local sv = HWH.sv
    local innerWidth = sv.barWidth - 2 * BAR_PADDING

    local ratio = math.max(0, (gcdDuration - sv.lineLead) / gcdDuration)
    if sv.barReverse then
        ratio = 1 - ratio -- en sens inverse, la ligne repère est miroir
    end

    local offset = math.floor(innerWidth * ratio) - 1
    offset = zo_clamp(offset, 0, innerWidth - LINE_WIDTH)

    HWH.line:ClearAnchors()
    HWH.line:SetAnchor(TOPLEFT, HWH.container, TOPLEFT, BAR_PADDING + offset, BAR_PADDING)
end

function HWH.ApplyLayout()
    local sv = HWH.sv
    local innerHeight = sv.barHeight - 2 * BAR_PADDING

    HWH.container:SetDimensions(sv.barWidth, sv.barHeight)
    HWH.bar:SetBarAlignment(sv.barReverse and BAR_ALIGNMENT_REVERSE or BAR_ALIGNMENT_NORMAL)
    HWH.line:SetDimensions(LINE_WIDTH, innerHeight)
    HWH.UpdateLinePosition()
end

-- Applique tous les réglages actifs à l'interface
function HWH.ApplyAll()
    HWH.ApplyLayout()
    HWH.ApplyPosition()
    HWH.ApplyLock()
    HWH.ApplyActivationMode()
end

-- Remet tous les réglages actifs (compte ou personnage) à leurs valeurs par défaut
function HWH.ResetSettings()
    for key, value in pairs(HWH.DEFAULTS) do
        if type(value) == "table" then
            HWH.sv[key] = ZO_DeepTableCopy(value)
        else
            HWH.sv[key] = value
        end
    end
    HWH.ApplyAll()
end

-- Bascule entre les réglages du compte et ceux du personnage
function HWH.SetAccountWide(useAccountWide)
    local charSV = HWH.charSV
    charSV.useAccountWide = useAccountWide

    if not useAccountWide and not charSV.hasOwnSettings then
        -- Première utilisation : le personnage part d'une copie des réglages du compte
        for key in pairs(HWH.DEFAULTS) do
            charSV[key] = ZO_DeepTableCopy({ HWH.accountSV[key] })[1]
        end
        charSV.hasOwnSettings = true
    end

    HWH.sv = useAccountWide and HWH.accountSV or charSV
    HWH.ApplyAll()
end

local function CreateWeavingBar()
    local wm = GetWindowManager()

    -- Conteneur principal
    local container = wm:CreateTopLevelWindow("HotheadsWeaveHelper_Main")
    container:SetClampedToScreen(true)
    container:SetHidden(true) -- le fragment HUD gère l'affichage
    container:SetHandler("OnMoveStop", SavePosition)

    -- Fond sombre
    local bg = wm:CreateControl("HotheadsWeaveHelper_BG", container, CT_BACKDROP)
    bg:SetAnchorFill()
    bg:SetCenterColor(0.1, 0.1, 0.1, 0.6)
    bg:SetEdgeColor(0, 0, 0, 1)
    bg:SetEdgeTexture("", 8, 1, 1)
    bg:SetDrawLevel(0)

    -- Jauge du GCD
    local bar = wm:CreateControl("HotheadsWeaveHelper_Bar", container, CT_STATUSBAR)
    bar:SetAnchor(TOPLEFT, container, TOPLEFT, BAR_PADDING, BAR_PADDING)
    bar:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, -BAR_PADDING, -BAR_PADDING)
    bar:SetMinMax(0, DEFAULT_GCD)
    bar:SetValue(0)
    bar:SetColor(1, 0, 0, 0.8)
    bar:SetDrawLevel(1)

    -- Ligne repère : moment visé pour l'attaque légère (dessinée par-dessus la jauge)
    local line = wm:CreateControl("HotheadsWeaveHelper_Line", container, CT_TEXTURE)
    line:SetColor(1, 1, 1, 0.9)
    line:SetDrawLevel(2)

    -- Message de retour au-dessus de la jauge
    local feedback = wm:CreateControl("HotheadsWeaveHelper_Feedback", container, CT_LABEL)
    feedback:SetFont("ZoFontWinH3")
    feedback:SetScale(1.1)
    feedback:SetAnchor(BOTTOM, container, TOP, 0, -10)
    feedback:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    feedback:SetDrawLevel(3)
    feedback:SetText("")

    HWH.container = container
    HWH.bg = bg
    HWH.bar = bar
    HWH.line = line
    HWH.feedback = feedback

    HWH.ApplyAll()

    -- Masque la jauge dans les menus, la carte, etc.
    local fragment = ZO_HUDFadeSceneFragment:New(container)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    -- Affichage / masquage du curseur : entrée et sortie du mode placement
    HUD_UI_SCENE:RegisterCallback("StateChange", function(oldState, newState)
        if newState == SCENE_SHOWN or newState == SCENE_HIDDEN then
            HWH.RefreshVisibility()
        end
    end)
end

local function ColorToHex(color)
    return string.format("%02X%02X%02X",
        math.floor(color[1] * 255), math.floor(color[2] * 255), math.floor(color[3] * 255))
end

-- Copie du message dans le chat, avec la compétence concernée
local function LogToChat(text, color, context)
    if not HWH.sv.logToChat then return end

    local message = string.format("|c%s[HWH] %s|r - %s", ColorToHex(color), text, context)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(message)
    else
        d(message)
    end
end

-- Joue un son à partir de sa clé dans la table SOUNDS
function HWH.PlayCue(soundKey)
    if soundKey and SOUNDS[soundKey] then
        PlaySound(SOUNDS[soundKey])
    end
end

-- kind : "Perfect", "Slow", "Missed" ou "Late"
-- wasActive : état actif au moment de la compétence, pour un verdict retardé
local function ShowFeedback(kind, text, context, wasActive)
    local active = HWH.IsActive()
    if wasActive ~= nil then active = wasActive end
    DebugLog("RESULT", string.format("%s | %s%s", text, context, active and "" or " (inactive)"))
    if not active then return end

    local sv = HWH.sv
    local color = sv["color" .. kind]

    LogToChat(text, color, context)

    HWH.feedback:SetText(text)
    HWH.feedback:SetColor(color[1], color[2], color[3], 1)

    EVENT_MANAGER:UnregisterForUpdate(HIDE_FEEDBACK_NAME)
    EVENT_MANAGER:RegisterForUpdate(HIDE_FEEDBACK_NAME, FEEDBACK_DURATION, function()
        EVENT_MANAGER:UnregisterForUpdate(HIDE_FEEDBACK_NAME)
        HWH.feedback:SetText("")
    end)
end

-- Aperçu d'un message (utilisé par le panneau de paramètres)
function HWH.PreviewFeedback(text, color)
    HWH.feedback:SetText(text)
    HWH.feedback:SetColor(color[1], color[2], color[3], 1)
end

local function UpdateGcdBar()
    local elapsed = GetGameTimeMilliseconds() - gcdStartTime

    if elapsed >= gcdDuration then
        HWH.bar:SetValue(gcdDuration)
        HWH.bar:SetColor(0, 1, 0, 0.8)
        EVENT_MANAGER:UnregisterForUpdate(TICK_NAME)

        DebugLog("READY", string.format("bar=%d ms", gcdDuration))

        -- Signal sonore : la compétence peut être relancée
        if HWH.sv.soundEnabled and HWH.IsActive() then
            HWH.PlayCue(HWH.sv.soundReady)
        end
    else
        HWH.bar:SetValue(elapsed)
    end
end

---------------------------------------------------------------------------
-- Logique de weaving
---------------------------------------------------------------------------

-- Allonge la jauge en cours si l'incantation / canalisation dure plus que le GCD
local function ApplyCastDuration(castDuration)
    local duration = math.max(castDuration, DEFAULT_GCD)
    if duration <= gcdDuration then return end

    gcdDuration = duration
    HWH.bar:SetMinMax(0, gcdDuration)
    HWH.UpdateLinePosition()
    DebugLog("BAR", string.format("extended to %d ms", gcdDuration))
end

-- Événement de début d'incantation / canalisation : sa valeur est la durée réelle en ms
local function OnCastBegin(castDuration)
    local now = GetGameTimeMilliseconds()

    if lastSkillCastTime > 0 and now - lastSkillCastTime <= CAST_EVENT_WINDOW then
        ApplyCastDuration(castDuration)
    else
        -- Arrivé avant l'événement de la compétence : appliqué au lancement
        pendingCastDuration = castDuration
        pendingCastTime = now
    end
end

local function OnLightAttack(now)
    -- Une même LA peut générer plusieurs événements de combat
    if now - lastLightAttackTime < LA_DEDUPE_MS then return end

    lastLightAttackTime = now

    -- LA arrivée juste après une compétence sans LA : elle compte pour cette compétence
    if graceSkillName and now - graceSkillTime <= HWH.sv.graceMs then
        EVENT_MANAGER:UnregisterForUpdate(GRACE_NAME)
        DebugLog("GRACE", string.format("LA +%d ms after %s counted as weave", now - graceSkillTime, graceSkillName))
        ShowFeedback("Perfect", string.format(HWH.L.PERFECT, 0), graceSkillName, graceSkillActive)
        graceSkillName = nil
        lightAttackConsumed = true
        return -- pas de contrôle de retard : cette LA appartient à la compétence en cours
    end

    lightAttackConsumed = false

    -- LA trop tardive après la fin du GCD de la compétence précédente
    if not lateCheckDone then
        lateCheckDone = true
        local lateBy = (now - lastSkillCastTime) - gcdDuration
        if lateBy > HWH.sv.lateMargin and lateBy < LA_SEQUENCE_BREAK then
            ShowFeedback("Late", string.format(HWH.L.LATE, lateBy), string.format(HWH.L.AFTER, lastSkillName))
        end
    end
end

local function OnCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
    -- Mode mannequin : mémorise le dernier coup porté à un mannequin
    if targetType == COMBAT_UNIT_TYPE_TARGET_DUMMY and COMBAT_UNIT_TYPE_TARGET_DUMMY then
        local wasActive = HWH.IsActive()
        lastDummyHitTime = GetGameTimeMilliseconds()
        if not wasActive then
            DebugLog("DUMMY", "dummy mode active")
            HWH.RefreshVisibility()
        end
    end

    if abilityActionSlotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then
        DebugLog("LA", string.format("%s result=%d", abilityName, result))
        local now = GetGameTimeMilliseconds()
        if result == LA_START_RESULT then
            lastLightAttackStartTime = now
            OnLightAttack(now)
        elseif lastLightAttackStartTime > 0 and now - lastLightAttackStartTime <= LA_DAMAGE_WINDOW then
            lastLightAttackStartTime = 0 -- dégâts d'une LA déjà comptée à son début
        else
            OnLightAttack(now) -- LA sans événement de début
        end
    elseif (result == ACTION_RESULT_BEGIN or result == ACTION_RESULT_BEGIN_CHANNEL)
            and abilityActionSlotType ~= ACTION_SLOT_TYPE_HEAVY_ATTACK
            and hitValue and hitValue > 0 then
        DebugLog("BEGIN", string.format("%s result=%d value=%d", abilityName, result, hitValue))
        OnCastBegin(hitValue)
    end
end

-- Entrée / sortie de combat : la jauge est vidée en sortant du combat
local function OnCombatStateChanged(eventCode, inCombat)
    isInCombat = inCombat
    DebugLog("COMBAT", inCombat and "enter" or "leave")
    if not inCombat then
        EVENT_MANAGER:UnregisterForUpdate(TICK_NAME)
        HWH.bar:SetValue(0)
        HWH.bar:SetColor(1, 0, 0, 0.8)
    end
    HWH.RefreshVisibility()
end

local function OnActionSlotAbilityUsed(eventCode, slotId)
    if slotId < FIRST_SKILL_SLOT or slotId > LAST_SKILL_SLOT then return end

    local sv = HWH.sv
    local now = GetGameTimeMilliseconds()
    local weaveTime = now - lastLightAttackTime
    local skillName = zo_strformat("<<1>>", GetSlotName(slotId))
    DebugLog("SKILL", string.format("slot=%d %s | since LA=%d ms%s", slotId, skillName, weaveTime, lightAttackConsumed and " (LA already used)" or ""))

    -- Analyse du weaving (LA -> compétence)
    -- Toute LA non utilisée depuis la compétence précédente compte ; au-delà du seuil parfait : LENT
    if lightAttackConsumed and sv.graceMs <= 0 then
        ShowFeedback("Missed", HWH.L.MISSED, skillName)
    elseif lightAttackConsumed then
        -- Attend brièvement une LA dont l'événement arriverait après celui de la compétence
        graceSkillName = skillName
        graceSkillTime = now
        graceSkillActive = HWH.IsActive()
        EVENT_MANAGER:UnregisterForUpdate(GRACE_NAME)
        EVENT_MANAGER:RegisterForUpdate(GRACE_NAME, sv.graceMs, function()
            EVENT_MANAGER:UnregisterForUpdate(GRACE_NAME)
            if graceSkillName then
                ShowFeedback("Missed", HWH.L.MISSED, graceSkillName, graceSkillActive)
                graceSkillName = nil
            end
        end)
    elseif weaveTime <= sv.perfectMax then
        ShowFeedback("Perfect", string.format(HWH.L.PERFECT, weaveTime), skillName)
    else
        ShowFeedback("Slow", string.format(HWH.L.SLOW, weaveTime), skillName)
    end

    lightAttackConsumed = true
    lastSkillCastTime = now
    lastSkillName = skillName
    lateCheckDone = false

    -- Démarrage de la jauge
    gcdDuration = DEFAULT_GCD
    if now - pendingCastTime <= CAST_EVENT_WINDOW then
        ApplyCastDuration(pendingCastDuration)
    end
    pendingCastTime = 0
    HWH.UpdateLinePosition()
    gcdStartTime = now
    HWH.bar:SetMinMax(0, gcdDuration)
    HWH.bar:SetValue(0)
    HWH.bar:SetColor(1, 0, 0, 0.8)

    EVENT_MANAGER:UnregisterForUpdate(TICK_NAME)
    EVENT_MANAGER:RegisterForUpdate(TICK_NAME, UPDATE_INTERVAL, UpdateGcdBar)
end

---------------------------------------------------------------------------
-- Commandes : /hwh lock | unlock | reset | log | debug | settings
---------------------------------------------------------------------------
local function OnSlashCommand(args)
    local command = zo_strlower(zo_strtrim(args or ""))

    if command == "lock" then
        HWH.sv.locked = true
        HWH.ApplyLock()
        Print(HWH.L.CHAT_LOCKED)
    elseif command == "unlock" then
        HWH.sv.locked = false
        HWH.ApplyLock()
        Print(HWH.L.CHAT_UNLOCKED)
    elseif command == "reset" then
        HWH.sv.offsetX = HWH.DEFAULTS.offsetX
        HWH.sv.offsetY = HWH.DEFAULTS.offsetY
        HWH.ApplyPosition()
        Print(HWH.L.CHAT_RESET)
    elseif command == "log" then
        HWH.sv.logToChat = not HWH.sv.logToChat
        Print(HWH.sv.logToChat and HWH.L.CHAT_LOG_ON or HWH.L.CHAT_LOG_OFF)
    elseif command == "debug" then
        if debugLog then
            Print(string.format(HWH.L.CHAT_DEBUG_OFF, #debugLog))
            debugLog = nil
        else
            HWH.accountSV.debugLog = {} -- un nouvel enregistrement remplace le précédent
            debugLog = HWH.accountSV.debugLog
            debugStartTime = GetGameTimeMilliseconds()
            Print(HWH.L.CHAT_DEBUG_ON)
        end
    elseif command == "settings" then
        if HWH.settingsPanel then
            LibAddonMenu2:OpenToPanel(HWH.settingsPanel)
        else
            Print(HWH.L.CHAT_NEED_LAM)
        end
    else
        Print("/hwh lock | unlock | reset | log | debug | settings")
    end
end

---------------------------------------------------------------------------
-- Initialisation
---------------------------------------------------------------------------
local function OnAddOnLoaded(event, addonName)
    if addonName ~= HWH.name then return end
    EVENT_MANAGER:UnregisterForEvent(HWH.name, EVENT_ADD_ON_LOADED)

    -- Réglages du compte et réglages du personnage (même fichier SavedVariables)
    local charDefaults = ZO_DeepTableCopy(HWH.DEFAULTS)
    charDefaults.useAccountWide = true    -- ce personnage utilise les réglages du compte
    charDefaults.hasOwnSettings = false   -- réglages propres déjà initialisés ?

    HWH.accountSV = ZO_SavedVars:NewAccountWide("HotheadsWeaveHelper_SV", 1, nil, HWH.DEFAULTS)
    HWH.charSV = ZO_SavedVars:NewCharacterIdSettings("HotheadsWeaveHelper_SV", 1, nil, charDefaults)
    HWH.sv = HWH.charSV.useAccountWide and HWH.accountSV or HWH.charSV

    isInCombat = IsUnitInCombat("player")
    CreateWeavingBar()

    if HWH.CreateSettings then
        HWH.CreateSettings()
    end

    EVENT_MANAGER:RegisterForEvent(HWH.name, EVENT_ACTION_SLOT_ABILITY_USED, OnActionSlotAbilityUsed)
    EVENT_MANAGER:RegisterForEvent(HWH.name, EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)

    -- Filtres : seulement les événements du joueur, sans erreurs
    EVENT_MANAGER:RegisterForEvent(HWH.name, EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(HWH.name, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)

    SLASH_COMMANDS["/hwh"] = OnSlashCommand
end

EVENT_MANAGER:RegisterForEvent(HWH.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
