-- ============================================================================
-- Aeternal Group Tools — Module Sortie / Session Tracker
-- Suivi des kills de groupe (vrais joueurs PvP via Kill Feed + LGB),
-- 100% des morts du groupe (EVENT_UNIT_DEATH_STATE_CHANGED, 0 trafic réseau),
-- pierres d'âme (Anachorète), balistes normales posées (AD/EP/DC),
-- AP locaux, timer (12h max, auto-clôture 1h déco) et Top 30 victimes.
-- Optimisé Console / Gamepad : zéro alloc inutile en gros combat, 0 fuite.
-- ============================================================================

local AGT = _G.AeternalGroupTools
if not AGT then return end

local Session = {}
AGT.Session = Session

-- Identifiants et limites strictes
local NS = "AeternalGroupTools_Session"
local PROTOCOL_ID_SESSION_STATS = 248
local TICK_LOOP_NAME = "AeternalGroupToolsSessionTick"
local SEND_THROTTLE_NAME = "AeternalGroupToolsSessionSend"
local STATS_SCENE_NAME = "AeternalGroupToolsStatsScene"
local RESET_DIALOG_NAME = "AeternalGroupTools_ResetOutingDialog"
local LHAS_SCENE_NAME = "LibHarvensAddonSettingsScene"
local LAM_ADDON_ID = "AeternalGroupToolsOptions"

local MAX_SESSION_SECONDS = 12 * 3600   -- 12 heures maximum (non réglable)
local MAX_OFFLINE_SECONDS = 3600        -- 1 heure sans connexion -> clôture auto
local HEARTBEAT_INTERVAL = 10           -- Mise à jour du timestamp toutes les 10s
local SEND_THROTTLE_MS = 1500           -- Envoi LibGroupBroadcast groupé (1.5s max)
local MAX_VICTIM_ENTRIES = 300          -- Plafond mémoire / SavedVariables des victimes
local MAX_TOP_VICTIMS = 30              -- Top 30 affiché dans le tableau
local MAX_RETICLE_CACHE = 250           -- Cache plat borné (@DisplayName -> classId)
local MAX_TEMP_CACHE = 48               -- Plafond dur du tampon anti-doublon Kill Feed
local DEDUPE_WINDOW_MS = 2000           -- Anti-doublon Kill Feed et morts
local VISIBLE_STATS_ROWS = 14           -- Lignes pré-allouées recyclées au scroll
local SCROLL_REPEAT_MS = 130            -- Délai de répétition des joysticks

-- Plages wraparound correspondant aux numBits du protocole LibGroupBroadcast (7 octets total)
local MOD_KB = 16384        -- 14 bits (0..16383)
local MOD_GEMS = 16384      -- 14 bits (0..16383)
local MOD_BALLISTAS = 4096  -- 12 bits (0..4095)
local MAX_SAFE_DELTA = 250  -- Protection anti-pic en cas de reset externe

-- Item IDs exacts des 3 balistes normales (AD / EP / DC)
local NORMAL_BALLISTA_IDS = {
    [36567] = true, -- Baliste du Domaine (AD)
    [36568] = true, -- Baliste du Pacte (EP)
    [36569] = true, -- Baliste de l'Alliance (DC)
}

-- Raccourcis locaux pour les événements chauds
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_abs = math.abs
local string_format = string.format
local table_sort = table.sort
local pairs = pairs
local pcall = pcall

local GetTimeStamp = GetTimeStamp
local GetFrameTimeMilliseconds = GetFrameTimeMilliseconds
local GetUnitName = GetUnitName
local GetUnitDisplayName = GetUnitDisplayName
local GetUnitClassId = GetUnitClassId
local GetUnitReaction = GetUnitReaction
local DoesUnitExist = DoesUnitExist
local AreUnitsEqual = AreUnitsEqual
local IsUnitGrouped = IsUnitGrouped
local IsUnitInCombat = IsUnitInCombat
local IsUnitPlayer = IsUnitPlayer
local IsInCyrodiil = IsInCyrodiil
local IsInAvAZone = IsInAvAZone
local IsActiveWorldBattleground = IsActiveWorldBattleground
local IsReticleHidden = IsReticleHidden
local GetInteractionType = GetInteractionType
local GetBagSize = GetBagSize
local GetItemType = GetItemType
local GetItemId = GetItemId
local ZO_ClearTable = ZO_ClearTable
local ZO_CommaDelimitNumber = ZO_CommaDelimitNumber

local BAG_ID_BACKPACK = BAG_BACKPACK or 1
local TYPE_SOUL_GEM = ITEMTYPE_SOUL_GEM or 19
local CURRENCY_AP = CURT_ALLIANCE_POINTS or 2
local LOC_CHARACTER = CURRENCY_LOCATION_CHARACTER or 0
local REACTION_HOSTILE = UNIT_REACTION_HOSTILE or 1
-- Interactions qui ne sont PAS une pose de baliste (banque, marchand, échange, courrier)
local BLOCKED_SIEGE_INTERACTIONS = {}
if INTERACTION_BANK then BLOCKED_SIEGE_INTERACTIONS[INTERACTION_BANK] = true end
if INTERACTION_GUILDBANK then BLOCKED_SIEGE_INTERACTIONS[INTERACTION_GUILDBANK] = true end
if INTERACTION_VENDOR then BLOCKED_SIEGE_INTERACTIONS[INTERACTION_VENDOR] = true end
if INTERACTION_TRADINGHOUSE then BLOCKED_SIEGE_INTERACTIONS[INTERACTION_TRADINGHOUSE] = true end
if INTERACTION_MAIL then BLOCKED_SIEGE_INTERACTIONS[INTERACTION_MAIL] = true end
if INTERACTION_TRADE then BLOCKED_SIEGE_INTERACTIONS[INTERACTION_TRADE] = true end

-- Raisons de changement de monnaie à ignorer (initialisation perso, banque, courrier, échange...)
local IGNORED_AP_REASONS = {}
if CURRENCY_CHANGE_REASON_PLAYER_INIT then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_PLAYER_INIT] = true end
if CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL] = true end
if CURRENCY_CHANGE_REASON_BANK_DEPOSIT then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_BANK_DEPOSIT] = true end
if CURRENCY_CHANGE_REASON_GUILD_BANK_WITHDRAWAL then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_GUILD_BANK_WITHDRAWAL] = true end
if CURRENCY_CHANGE_REASON_GUILD_BANK_DEPOSIT then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_GUILD_BANK_DEPOSIT] = true end
if CURRENCY_CHANGE_REASON_TRADE then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_TRADE] = true end
if CURRENCY_CHANGE_REASON_MAIL then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_MAIL] = true end
if CURRENCY_CHANGE_REASON_VENDOR then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_VENDOR] = true end
if CURRENCY_CHANGE_REASON_JUMP_FAILURE_REFUND then IGNORED_AP_REASONS[CURRENCY_CHANGE_REASON_JUMP_FAILURE_REFUND] = true end

-- État interne en mémoire (pré-alloué, borné, réutilisé)
local S = {
    initialized = false,
    playerReady = false,
    protocol = nil,
    tickActive = false,
    sendPending = false,
    heartbeatCounter = 0,
    playerAccount = "",
    -- Références LHAS résolues à la volée pour rafraîchir le timer en direct sans saut de curseur
    lhasAddon = nil,
    lhasStatusSetting = nil,
    -- Tampon réutilisable pour l'envoi réseau (zéro alloc)
    reusablePayload = { kb = 0, gems = 0, ballistas = 0 },
    -- Comptes actuellement dans le groupe (filtre Top 30 et purge baselines)
    groupAccounts = {},
    -- Baselines par compte (@DisplayName) pour calculer les deltas reçus des équipiers
    peerBaselines = {},
    -- Anti-doublon des morts par compte (@DisplayName -> ms)
    lastDeathMs = {},
    -- Caches des slots suivis dans BAG_BACKPACK (pierres d'âme & balistes normales)
    soulGemSlots = {},
    ballistaSlots = {},
    -- Tampon borné anti-doublon Kill Feed (uniquement pour les kills du groupe)
    recentKillFeed = {},
    recentKillFeedCount = 0,
    -- Cache plat borné des joueurs ennemis visés (@DisplayName -> classId, zéro sous-table)
    reticleCache = {},
    reticleCacheCount = 0,
    -- Contrôles HUD & Panneau Stats
    hudRoot = nil,
    hudUI = nil,
    statsScene = nil,
    statsWin = nil,
    statsUI = nil,
    statsOpen = false,
    activeTab = 1,          -- 1 = Alliés, 2 = Top 30 Victimes
    scrollOffset = 1,
    lastScrollMs = 0,
    flatRows = {},
    flatRowCount = 0,
    reusableAccounts = {},
    reusableChars = {},
    reusableVictims = {},
    keybindGroup = nil,
    inputHandler = nil,
    STR = nil,
    ICONS = nil,
}

-- Déclaration anticipée pour comparaison de référence dans LHAS
local GetLAMStatusText

-- ============================================================================
-- UTILITAIRES INTERNES & ICÔNES MANETTE OFFICIELLES (PS5 / XBOX AUTO)
-- ============================================================================

local function FormatGamepadIcon(keyCode, size, fallbackText)
    if keyCode and GetGamepadIconPathForKeyCode and zo_iconFormat then
        local path = GetGamepadIconPathForKeyCode(keyCode)
        if path and path ~= "" then
            return zo_iconFormat(path, size or 24, size or 24)
        end
    end
    return fallbackText or ""
end

local function InitStrings()
    local T = AGT.Shared.T

    -- Résolution des icônes officielles de la console active (PS5 ou Xbox)
    local icoLB   = FormatGamepadIcon(KEY_GAMEPAD_LEFT_SHOULDER, 26, "[L1/LB]")
    local icoRB   = FormatGamepadIcon(KEY_GAMEPAD_RIGHT_SHOULDER, 26, "[R1/RB]")
    local icoLStk = FormatGamepadIcon(KEY_GAMEPAD_LEFT_STICK, 24, "L")
    local icoRStk = FormatGamepadIcon(KEY_GAMEPAD_RIGHT_STICK, 24, "R")
    local icoBack = FormatGamepadIcon(KEY_GAMEPAD_BUTTON_2, 24, "[O/B]")
    local icoConf = FormatGamepadIcon(KEY_GAMEPAD_BUTTON_1, 24, "[X/A]")

    local scrollIcons = string_format("%s%s", icoLStk, icoRStk)

    S.ICONS = {
        lb = icoLB,
        rb = icoRB,
        scroll = scrollIcons,
        back = icoBack,
        confirm = icoConf,
    }

    S.STR = {
        HUD_KILLS          = T("Kills: %d  |  %s", "Kills : %d  |  %s"),
        HUD_PAUSED         = T("[PAUSED] Kills: %d  |  %s", "[PAUSE] Kills : %d  |  %s"),
        HUD_ENDED          = T("[ENDED] Kills: %d  |  %s", "[FINI] Kills : %d  |  %s"),
        STATUS_TITLE       = T("Current Outing Status", "Statut de la sortie actuelle"),
        STATUS_IDLE        = T("|cAAAAAAInactive|r", "|cAAAAAAInactif|r"),
        STATUS_RUNNING     = T("|c33FF44Running|r  |  Kills: %d  |  Time: %s  |  AP: %s", "|c33FF44En cours|r  |  Kills : %d  |  Temps : %s  |  AP : %s"),
        STATUS_PAUSED      = T("|cFFDD22Paused|r  |  Kills: %d  |  Time: %s  |  AP: %s", "|cFFDD22En pause|r  |  Kills : %d  |  Temps : %s  |  AP : %s"),
        STATUS_ENDED       = T("|cFF8822Ended|r  |  Kills: %d  |  Time: %s  |  AP: %s", "|cFF8822Terminée|r  |  Kills : %d  |  Temps : %s  |  AP : %s"),
        PANEL_TITLE        = T("OUTING SUMMARY", "RÉSUMÉ DE LA SORTIE"),
        TAB_ALLIES         = string_format("%s  %s", icoLB, T("Group Performance", "Performances du groupe")),
        TAB_VICTIMS        = string_format("%s  %s", T("Top 30 Victims", "Top 30 Victimes"), icoRB),
        SUMMARY_LINE       = T("Total Kills: |cFFFFFF%d|r    Duration: |cFFFFFF%s|r    AP Gained: |c33FF44%s|r    Allies: |cFFFFFF%d|r",
                               "Kills totaux : |cFFFFFF%d|r    Durée : |cFFFFFF%s|r    AP gagnés : |c33FF44%s|r    Alliés : |cFFFFFF%d|r"),
        COL_PLAYER         = T("Player / Class", "Joueur / Classe"),
        COL_KILLS          = T("Kills", "Kills"),
        COL_DEATHS         = T("Deaths", "Morts"),
        COL_GEMS           = T("Soul Gems", "Pierres"),
        COL_BALLISTAS      = T("Ballistas", "Balistes"),
        COL_ENEMY          = T("Enemy", "Ennemi"),
        COL_COUNT          = T("Killed", "Tué"),
        NO_DATA            = T("No data recorded yet.", "Aucune donnée enregistrée pour le moment."),
        SCROLL_HINT        = string_format(
            T("Showing %%d-%%d of %%d    |    %s Scroll    |    %s%s Tabs    |    %s Close",
              "Affichage %%d-%%d sur %%d    |    %s Défiler    |    %s%s Onglets    |    %s Fermer"),
            scrollIcons, icoLB, icoRB, icoBack
        ),
        VIEW_BTN_TOOLTIP   = string_format(
            T("Opens the Gamepad stats panel (%s%s switch tabs, %s scroll, %s close). Available while running, paused, or ended.",
              "Ouvre le panneau de stats Gamepad (%s%s changer d'onglet, %s défiler, %s fermer). Disponible en cours, en pause ou terminée."),
            icoLB, icoRB, scrollIcons, icoBack
        ),
        RESET_DIALOG_TITLE = T("Reset Outing Stats?", "Réinitialiser la sortie ?"),
        RESET_DIALOG_BODY  = T(
            "All recorded kills, deaths, soul gems, ballistas, AP, and Top 30 victims will be permanently cleared across all characters.",
            "Tous les kills, morts, pierres d'âme, balistes, AP et le Top 30 victimes seront définitivement effacés sur tous vos personnages."
        ),
        KEY_TAB_ALLIES     = T("Group", "Groupe"),
        KEY_TAB_VICTIMS    = T("Top 30 Victims", "Top 30 Victimes"),
        BADGE_RUNNING      = T("RUNNING", "EN COURS"),
        BADGE_PAUSED       = T("PAUSED", "EN PAUSE"),
        BADGE_ENDED        = T("ENDED", "TERMINÉE"),
        CHARS_TAG          = T("(%d chars)", "(%d persos)"),
    }
end

local function CleanUnitName(rawName)
    if not rawName or rawName == "" then return "" end
    return rawName:gsub("%^.*$", "")
end

local function FormatDuration(totalSec)
    local sec = math_max(0, math_min(MAX_SESSION_SECONDS, math_floor(totalSec or 0)))
    local h = math_floor(sec / 3600)
    local m = math_floor((sec % 3600) / 60)
    local s = sec % 60
    return string_format("%02d:%02d:%02d", h, m, s)
end

local function FormatNumber(n)
    if ZO_CommaDelimitNumber then
        return ZO_CommaDelimitNumber(math_floor(n or 0))
    end
    return tostring(math_floor(n or 0))
end

local function GetState()
    local sv = AGT.savedVars
    if not sv then return nil end
    return sv.sessionState
end

local function GetCurrentElapsedSeconds()
    local st = GetState()
    if not st then return 0 end
    local total = st.elapsedSec or 0
    if st.status == "RUNNING" and (st.segmentStartTs or 0) > 0 then
        local delta = GetTimeStamp() - st.segmentStartTs
        if delta > 0 then
            total = total + delta
        end
    end
    if total > MAX_SESSION_SECONDS then
        total = MAX_SESSION_SECONDS
    end
    return total
end

local function PutTimedKillFeed(key, nowMs)
    if S.recentKillFeedCount >= MAX_TEMP_CACHE then
        local remaining = 0
        for k, ts in pairs(S.recentKillFeed) do
            if (nowMs - ts) > DEDUPE_WINDOW_MS then
                S.recentKillFeed[k] = nil
            else
                remaining = remaining + 1
            end
        end
        if remaining >= MAX_TEMP_CACHE then
            ZO_ClearTable(S.recentKillFeed)
            remaining = 0
        end
        S.recentKillFeedCount = remaining
    end

    if S.recentKillFeed[key] == nil then
        S.recentKillFeedCount = S.recentKillFeedCount + 1
    end
    S.recentKillFeed[key] = nowMs
end

local function ClearAllTempCaches()
    ZO_ClearTable(S.recentKillFeed)
    S.recentKillFeedCount = 0
    ZO_ClearTable(S.reticleCache)
    S.reticleCacheCount = 0
    ZO_ClearTable(S.lastDeathMs)
end

-- Résout les références LibHarvensAddonSettings (Console) pour mise à jour live sans saut de curseur
local function EnsureLHASHandles()
    if S.lhasAddon and S.lhasStatusSetting then return true end
    if not LibAddonMenu2 or not LibAddonMenu2.LHASConversion or not LibAddonMenu2.LHASConversion.settingTables then
        return false
    end

    local addon = LibAddonMenu2.LHASConversion.settingTables[LAM_ADDON_ID]
    if not addon or not addon.settings then return false end
    S.lhasAddon = addon

    for i = 1, #addon.settings do
        local setting = addon.settings[i]
        if setting and setting.labelText == GetLAMStatusText then
            S.lhasStatusSetting = setting
            break
        end
    end

    return S.lhasAddon ~= nil
end

local function RefreshMenuUI(fullUpdate)
    -- Mode Console (LibHarvensAddonSettings via LAM2)
    if SCENE_MANAGER and SCENE_MANAGER:IsShowing(LHAS_SCENE_NAME) then
        if EnsureLHASHandles() and S.lhasAddon.selected then
            if fullUpdate then
                S.lhasAddon:UpdateControls()
                if LibHarvensAddonSettings and LibHarvensAddonSettings.scrollList and LibHarvensAddonSettings.scrollList.keybindStripDescriptor then
                    KEYBIND_STRIP:UpdateKeybindButtonGroup(LibHarvensAddonSettings.scrollList.keybindStripDescriptor)
                end
            elseif S.lhasStatusSetting and S.lhasStatusSetting.control then
                -- Actualisation légère du seul label de statut (zéro reconstruction de liste, curseur intact)
                S.lhasStatusSetting:UpdateControl()
            end
        end
    end

    -- Mode PC fallback (LAM2 natif)
    if AGT.lamPanel and CALLBACK_MANAGER then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", AGT.lamPanel)
    end
end

local function ComputeWrappedDelta(newVal, prevVal, modBase)
    local delta = (newVal - prevVal) % modBase
    if delta > MAX_SAFE_DELTA then
        return 0
    end
    return delta
end

-- ============================================================================
-- GESTION DES MEMBRES, GROUPE ACTIF, SWITCH DE PERSONNAGES & VICTIMES
-- ============================================================================

local function RefreshPlayerAccount()
    local acc = GetUnitDisplayName("player")
    if not acc or acc == "" then
        acc = CleanUnitName(GetUnitName("player"))
    end
    S.playerAccount = acc or ""
end

local function EnsureMemberEntry(accountName, charName, classId)
    local st = GetState()
    if not st or not accountName or accountName == "" then return nil, nil end

    local members = st.members
    local m = members[accountName]
    if not m then
        m = {
            account = accountName,
            kb = 0,
            deaths = 0,
            gems = 0,
            ballistas = 0,
            chars = {},
        }
        members[accountName] = m
    else
        if m.ballistas == nil then m.ballistas = 0 end
    end

    local c = nil
    if charName and charName ~= "" then
        local cleanChar = CleanUnitName(charName)
        c = m.chars[cleanChar]
        if not c then
            c = {
                name = cleanChar,
                classId = classId or 0,
                kb = 0,
                deaths = 0,
                gems = 0,
                ballistas = 0,
            }
            m.chars[cleanChar] = c
        else
            if c.ballistas == nil then c.ballistas = 0 end
            if classId and classId > 0 and (not c.classId or c.classId == 0) then
                c.classId = classId
            end
        end
    end

    return m, c
end

local function SyncGroupAccountsAndParticipants()
    RefreshPlayerAccount()
    ZO_ClearTable(S.groupAccounts)

    local st = GetState()
    local isRunning = (st ~= nil and st.status == "RUNNING")

    if isRunning and S.playerAccount ~= "" then
        EnsureMemberEntry(S.playerAccount, GetUnitName("player"), GetUnitClassId("player"))
    end

    if IsUnitGrouped("player") then
        for i = 1, 12 do
            local tag = "group" .. i
            if DoesUnitExist(tag) then
                local acc = GetUnitDisplayName(tag)
                if not acc or acc == "" then acc = CleanUnitName(GetUnitName(tag)) end
                if acc and acc ~= "" then
                    S.groupAccounts[acc] = true
                    if isRunning and not AreUnitsEqual(tag, "player") then
                        EnsureMemberEntry(acc, GetUnitName(tag), GetUnitClassId(tag))
                    end
                end
            end
        end
    end

    -- Purge immédiate des baselines et timers de mort des joueurs ayant quitté le groupe
    for acc in pairs(S.peerBaselines) do
        if not S.groupAccounts[acc] then
            S.peerBaselines[acc] = nil
        end
    end
    for acc in pairs(S.lastDeathMs) do
        if acc ~= S.playerAccount and not S.groupAccounts[acc] then
            S.lastDeathMs[acc] = nil
        end
    end
end

local function AddStatsToMember(accountName, charName, classId, dKB, dDeaths, dGems, dBallistas)
    local st = GetState()
    if not st or st.status ~= "RUNNING" then return end

    local m, c = EnsureMemberEntry(accountName, charName, classId)
    if not m then return end

    if dKB ~= 0 then
        m.kb = math_max(0, (m.kb or 0) + dKB)
        st.totalGroupKills = math_max(0, (st.totalGroupKills or 0) + dKB)
        if c then c.kb = math_max(0, (c.kb or 0) + dKB) end
    end
    if dDeaths ~= 0 then
        m.deaths = math_max(0, (m.deaths or 0) + dDeaths)
        if c then c.deaths = math_max(0, (c.deaths or 0) + dDeaths) end
    end
    if dGems ~= 0 then
        m.gems = math_max(0, (m.gems or 0) + dGems)
        if c then c.gems = math_max(0, (c.gems or 0) + dGems) end
    end
    if dBallistas ~= 0 then
        m.ballistas = math_max(0, (m.ballistas or 0) + dBallistas)
        if c then c.ballistas = math_max(0, (c.ballistas or 0) + dBallistas) end
    end

    Session.RefreshHUD()
    if S.statsOpen then
        Session.RefreshStatsPanel()
    end
end

local function RecordVictimKill(victimDisplayName, cleanVictimChar)
    local st = GetState()
    if not st or st.status ~= "RUNNING" then return end

    local key = (victimDisplayName and victimDisplayName ~= "") and victimDisplayName or cleanVictimChar
    if not key or key == "" then return end

    -- Lecture directe O(1) du cache plat (@DisplayName -> classId)
    local classId = (victimDisplayName and S.reticleCache[victimDisplayName]) or 0

    local victims = st.victims
    local entry = victims[key]
    if entry then
        entry.count = entry.count + 1
        if classId > 0 then
            entry.classId = classId
        end
        if cleanVictimChar and cleanVictimChar ~= "" and entry.lastChar ~= cleanVictimChar then
            entry.lastChar = cleanVictimChar
        end
        return
    end

    -- Plafond strict pour éviter le gonflement des SavedVariables (évince une entrée à 1 kill si plein)
    if (st.victimCount or 0) >= MAX_VICTIM_ENTRIES then
        local evictKey = nil
        for k, v in pairs(victims) do
            if v.count <= 1 then
                evictKey = k
                break
            end
        end
        if not evictKey then return end
        victims[evictKey] = nil
        st.victimCount = math_max(0, (st.victimCount or 1) - 1)
    end

    st.victimCount = (st.victimCount or 0) + 1
    victims[key] = {
        name = key,
        lastChar = cleanVictimChar or "",
        classId = classId,
        count = 1,
    }
end

-- ============================================================================
-- DIFFUSION LIBGROUPBROADCAST (Protocole 248 : 7 octets, throttlé 1.5s)
-- ============================================================================

local function FlushBroadcastStats()
    S.sendPending = false
    EVENT_MANAGER:UnregisterForUpdate(SEND_THROTTLE_NAME)

    if not S.protocol or not IsUnitGrouped("player") then return end
    local lc = AGT.savedVars and AGT.savedVars.localCounters
    if not lc then return end

    S.reusablePayload.kb = lc.kb or 0
    S.reusablePayload.gems = lc.gems or 0
    S.reusablePayload.ballistas = lc.ballistas or 0
    S.protocol:Send(S.reusablePayload)
end

local function QueueBroadcastStats()
    if not S.protocol or not IsUnitGrouped("player") then return end
    if not S.sendPending then
        S.sendPending = true
        EVENT_MANAGER:RegisterForUpdate(SEND_THROTTLE_NAME, SEND_THROTTLE_MS, FlushBroadcastStats)
    end
end

local function OnSessionStatsReceived(unitTag, data)
    if not data or AreUnitsEqual(unitTag, "player") then return end
    if not IsUnitGrouped("player") then return end

    local acc = GetUnitDisplayName(unitTag)
    if not acc or acc == "" then acc = CleanUnitName(GetUnitName(unitTag)) end
    if not acc or acc == "" then return end

    S.groupAccounts[acc] = true

    local kb = data.kb or 0
    local gems = data.gems or 0
    local ballistas = data.ballistas or 0

    local base = S.peerBaselines[acc]
    if not base then
        S.peerBaselines[acc] = { kb = kb, gems = gems, ballistas = ballistas }
        local st = GetState()
        if st and st.status == "RUNNING" then
            EnsureMemberEntry(acc, GetUnitName(unitTag), GetUnitClassId(unitTag))
        end
        return
    end

    local dKB = ComputeWrappedDelta(kb, base.kb, MOD_KB)
    local dGems = ComputeWrappedDelta(gems, base.gems, MOD_GEMS)
    local dBallistas = ComputeWrappedDelta(ballistas, base.ballistas, MOD_BALLISTAS)

    base.kb = kb
    base.gems = gems
    base.ballistas = ballistas

    if dKB > 0 or dGems > 0 or dBallistas > 0 then
        AddStatsToMember(acc, GetUnitName(unitTag), GetUnitClassId(unitTag), dKB, 0, dGems, dBallistas)
    end
end

local function SetupSessionProtocol()
    local handler = AGT.lgbHandler
    if not handler or not LibGroupBroadcast then return end

    local ok, proto = pcall(function()
        local p = handler:DeclareProtocol(PROTOCOL_ID_SESSION_STATS, "AeternalSessionStats")
        p:AddField(LibGroupBroadcast.CreateNumericField("kb", {
            numBits = 14, minValue = 0, trimValues = true, defaultValue = 0,
        }))
        p:AddField(LibGroupBroadcast.CreateNumericField("gems", {
            numBits = 14, minValue = 0, trimValues = true, defaultValue = 0,
        }))
        p:AddField(LibGroupBroadcast.CreateNumericField("ballistas", {
            numBits = 12, minValue = 0, trimValues = true, defaultValue = 0,
        }))
        p:OnData(OnSessionStatsReceived)
        p:Finalize({
            isRelevantInCombat = true,
            replaceQueuedMessages = true,
        })
        return p
    end)

    if ok and proto then
        S.protocol = proto
    end
end

-- ============================================================================
-- CAPTEURS LOCAUX ULTRA-LÉGERS (Kills PvP, Morts natives, Pierres, Balistes, AP)
-- ============================================================================

local function IncrementLocalCounters(dKB, dGems, dBallistas)
    local sv = AGT.savedVars
    if not sv or not sv.localCounters then return end
    local lc = sv.localCounters

    if dKB ~= 0 then lc.kb = ((lc.kb or 0) + dKB) % MOD_KB end
    if dGems ~= 0 then lc.gems = ((lc.gems or 0) + dGems) % MOD_GEMS end
    if dBallistas ~= 0 then lc.ballistas = ((lc.ballistas or 0) + dBallistas) % MOD_BALLISTAS end

    -- Diffuser au groupe (même si nous n'avons pas lancé de sortie, un allié en a peut-être une !)
    QueueBroadcastStats()

    -- Mettre à jour notre propre sortie si elle est en cours (y compris en solo)
    if S.playerAccount == "" then RefreshPlayerAccount() end
    AddStatsToMember(S.playerAccount, GetUnitName("player"), GetUnitClassId("player"), dKB, 0, dGems, dBallistas)
end

local function IsInPvPZone()
    return IsInAvAZone() or IsActiveWorldBattleground()
end

-- Comptage 100% fiable des morts (Explosion pestiférée, huile, chute, gardes...) avec anti-doublon 2s
local function RecordAccountDeath(accountName, charName, classId)
    if not IsInPvPZone() then return end
    local st = GetState()
    if not st or st.status ~= "RUNNING" then return end
    if not accountName or accountName == "" then return end

    local nowMs = GetFrameTimeMilliseconds()
    local prevMs = S.lastDeathMs[accountName]
    if prevMs and (nowMs - prevMs) < DEDUPE_WINDOW_MS then
        return
    end
    S.lastDeathMs[accountName] = nowMs

    AddStatsToMember(accountName, charName, classId, 0, 1, 0, 0)
end

-- Appelé directement par AeternalGroupTools.lua sur EVENT_UNIT_DEATH_STATE_CHANGED (zéro trafic réseau)
function Session.OnGroupMemberDied(unitTag)
    if not unitTag or not DoesUnitExist(unitTag) then return end
    if AreUnitsEqual(unitTag, "player") then
        if S.playerAccount == "" then RefreshPlayerAccount() end
        RecordAccountDeath(S.playerAccount, GetUnitName("player"), GetUnitClassId("player"))
        return
    end

    local acc = GetUnitDisplayName(unitTag)
    if not acc or acc == "" then acc = CleanUnitName(GetUnitName(unitTag)) end
    RecordAccountDeath(acc, GetUnitName(unitTag), GetUnitClassId(unitTag))
end

local function OnPlayerDead()
    if S.playerAccount == "" then RefreshPlayerAccount() end
    RecordAccountDeath(S.playerAccount, GetUnitName("player"), GetUnitClassId("player"))
end

-- Kill Feed JcJ : filtrage immédiat sur toi/ton groupe (95% des kills Cyrodiil sortent avec 0 allocation)
local function OnPvPKillFeedDeath(_, _, killerDisplayName, _, _, _, victimDisplayName, victimCharName)
    if not IsInPvPZone() then return end
    if not killerDisplayName or killerDisplayName == "" or not victimDisplayName or victimDisplayName == "" then
        return
    end

    if S.playerAccount == "" then RefreshPlayerAccount() end
    local myAcc = S.playerAccount

    -- Sortie ultra-rapide (0 alloc) si le tueur n'est ni toi ni un membre de ton groupe
    local isMyKill = (killerDisplayName == myAcc)
    local isGroupKill = (not isMyKill) and (S.groupAccounts[killerDisplayName] == true)
    if not isMyKill and not isGroupKill then return end

    -- Ignorer suicide ou victime alliée
    if killerDisplayName == victimDisplayName or victimDisplayName == myAcc or S.groupAccounts[victimDisplayName] then
        return
    end

    local nowMs = GetFrameTimeMilliseconds()
    local dedupeKey = killerDisplayName .. ">" .. victimDisplayName
    local prevTs = S.recentKillFeed[dedupeKey]
    if prevTs and (nowMs - prevTs) < DEDUPE_WINDOW_MS then
        return
    end
    PutTimedKillFeed(dedupeKey, nowMs)

    -- 1. Top 30 Victimes (uniquement les vrais joueurs ennemis tués par toi ou ton groupe)
    local st = GetState()
    if st and st.status == "RUNNING" then
        RecordVictimKill(victimDisplayName, CleanUnitName(victimCharName))
    end

    -- 2. Ton propre coup fatal (diffusé au groupe via LibGroupBroadcast)
    if isMyKill then
        IncrementLocalCounters(1, 0, 0)
    end
end

-- Cache plat des joueurs ennemis visés (@DisplayName -> classId) : 0 gsub, 0 sous-table, 0 garde
local function OnReticleTargetChanged()
    local st = GetState()
    if not st or st.status ~= "RUNNING" then return end
    if not IsInPvPZone() then return end
    if not DoesUnitExist("reticleover") then return end
    if not IsUnitPlayer("reticleover") then return end
    if GetUnitReaction("reticleover") ~= REACTION_HOSTILE then return end

    local displayName = GetUnitDisplayName("reticleover")
    if not displayName or displayName == "" then return end

    local classId = GetUnitClassId("reticleover") or 0
    if classId <= 0 then return end

    if S.reticleCache[displayName] == nil then
        if S.reticleCacheCount >= MAX_RETICLE_CACHE then
            ZO_ClearTable(S.reticleCache)
            S.reticleCacheCount = 0
        end
        S.reticleCacheCount = S.reticleCacheCount + 1
    end
    S.reticleCache[displayName] = classId

    -- Rétro-remplit la classe sur une victime déjà enregistrée si elle était inconnue
    local v = st.victims and st.victims[displayName]
    if v and (not v.classId or v.classId == 0) then
        v.classId = classId
    end
end

-- Scan unique du sac au chargement / changement de zone (pierres d'âme + balistes normales)
local function ScanBackpackTrackedItems()
    ZO_ClearTable(S.soulGemSlots)
    ZO_ClearTable(S.ballistaSlots)
    local bagSize = GetBagSize(BAG_ID_BACKPACK) or 0
    for slotIndex = 0, bagSize - 1 do
        local itemType = GetItemType(BAG_ID_BACKPACK, slotIndex)
        if itemType == TYPE_SOUL_GEM then
            S.soulGemSlots[slotIndex] = true
        elseif NORMAL_BALLISTA_IDS[GetItemId(BAG_ID_BACKPACK, slotIndex)] then
            S.ballistaSlots[slotIndex] = true
        end
    end
end

local function OnBackpackSlotUpdate(_, bagId, slotIndex, _, _, _, stackCountChange)
    local itemType = GetItemType(bagId, slotIndex)
    local isGem = (itemType == TYPE_SOUL_GEM)
    local wasGem = (S.soulGemSlots[slotIndex] == true)

    if isGem then
        S.soulGemSlots[slotIndex] = true
    elseif wasGem then
        S.soulGemSlots[slotIndex] = nil
    end

    local isBallista = (not isGem) and (NORMAL_BALLISTA_IDS[GetItemId(bagId, slotIndex)] == true)
    local wasBallista = (S.ballistaSlots[slotIndex] == true)

    if isBallista then
        S.ballistaSlots[slotIndex] = true
    elseif wasBallista then
        S.ballistaSlots[slotIndex] = nil
    end

    if not stackCountChange or stackCountChange >= 0 then return end

    -- 1. Pierres d'âme consommées en combat (Puissance de l'anachorète)
    if (isGem or wasGem) and IsUnitInCombat("player") then
        IncrementLocalCounters(0, -stackCountChange, 0)
        return
    end

    -- 2. Balistes normales posées en Cyrodiil (accepte INTERACTION_NONE et INTERACTION_SIEGE, ignore banque/marchand/inventaire)
    if (isBallista or wasBallista) and IsInCyrodiil() then
        local inter = GetInteractionType()
        local inBlockedMenu = SCENE_MANAGER and (
            SCENE_MANAGER:IsShowing("gamepad_inventory_root")
            or SCENE_MANAGER:IsShowing("inventory")
            or SCENE_MANAGER:IsShowing("gamepad_banking")
            or SCENE_MANAGER:IsShowing("gamepad_guild_bank")
            or SCENE_MANAGER:IsShowing("mailGamepad")
            or SCENE_MANAGER:IsShowing("gamepad_trade")
            or SCENE_MANAGER:IsShowing("gamepad_store")
        )
        if not BLOCKED_SIEGE_INTERACTIONS[inter] and not inBlockedMenu then
            IncrementLocalCounters(0, 0, -stackCountChange)
        end
    end
end

-- Suivi des Points d'Alliance gagnés localement (hors init perso, banque, courrier...)
local function OnCurrencyUpdate(_, currencyType, currencyLocation, newAmount, oldAmount, reason)
    if not S.playerReady then return end
    if currencyType ~= CURRENCY_AP then return end
    if currencyLocation ~= LOC_CHARACTER then return end
    if reason and IGNORED_AP_REASONS[reason] then return end

    local delta = (newAmount or 0) - (oldAmount or 0)
    if delta <= 0 then return end

    local st = GetState()
    if st and st.status == "RUNNING" then
        st.apGained = (st.apGained or 0) + delta
        if S.statsOpen then
            Session.RefreshStatsPanel()
        end
    end
end

-- ============================================================================
-- CYCLE DE VIE DE LA SORTIE (Start, Pause, End, Reset, Limite 12h & 1h Déco)
-- ============================================================================

local function UpdateSessionLoopState()
    local st = GetState()
    local needTick = st and (st.status == "RUNNING" or st.status == "PAUSED")
    if needTick then
        if not S.tickActive then
            S.tickActive = true
            S.heartbeatCounter = 0
            EVENT_MANAGER:RegisterForUpdate(TICK_LOOP_NAME, 1000, Session.OnSecondTick)
        end
    else
        if S.tickActive then
            S.tickActive = false
            EVENT_MANAGER:UnregisterForUpdate(TICK_LOOP_NAME)
        end
    end
end

local function CheckTimeoutAndOfflineLimits()
    local st = GetState()
    if not st then return end
    if st.status ~= "RUNNING" and st.status ~= "PAUSED" then return end

    local now = GetTimeStamp()
    local lastHb = st.lastHeartbeatTs or 0

    -- Si le joueur n'a vraiment pas été connecté pendant >= 1 heure -> clôture auto
    if lastHb > 0 and (now - lastHb) >= MAX_OFFLINE_SECONDS then
        if st.status == "RUNNING" and (st.segmentStartTs or 0) > 0 then
            local validSeg = math_max(0, lastHb - st.segmentStartTs)
            st.elapsedSec = math_min(MAX_SESSION_SECONDS, (st.elapsedSec or 0) + validSeg)
        end
        st.segmentStartTs = 0
        st.status = "ENDED"
        st.lastHeartbeatTs = now
        UpdateSessionLoopState()
        return
    end

    -- Vérifie la limite stricte des 12 heures
    if st.status == "RUNNING" then
        local total = GetCurrentElapsedSeconds()
        if total >= MAX_SESSION_SECONDS then
            st.elapsedSec = MAX_SESSION_SECONDS
            st.segmentStartTs = 0
            st.status = "ENDED"
            st.lastHeartbeatTs = now
            UpdateSessionLoopState()
            return
        end
    end

    st.lastHeartbeatTs = now
end

function Session.OnSecondTick()
    local st = GetState()
    if not st then
        UpdateSessionLoopState()
        return
    end

    local now = GetTimeStamp()
    S.heartbeatCounter = S.heartbeatCounter + 1
    if S.heartbeatCounter >= HEARTBEAT_INTERVAL then
        S.heartbeatCounter = 0
        st.lastHeartbeatTs = now
    end

    if st.status == "RUNNING" then
        local total = GetCurrentElapsedSeconds()
        if total >= MAX_SESSION_SECONDS then
            st.elapsedSec = MAX_SESSION_SECONDS
            st.segmentStartTs = 0
            st.status = "ENDED"
            st.lastHeartbeatTs = now
            UpdateSessionLoopState()
            Session.RefreshHUD()
            if S.statsOpen then Session.RefreshStatsPanel() end
            RefreshMenuUI(true)
            return
        end

        Session.RefreshHUD()
        if S.statsOpen then
            Session.RefreshStatsHeaderOnly()
        end
        -- Mise à jour légère en direct du timer / kills / AP dans le menu console (si ouvert)
        RefreshMenuUI(false)
    end
end

function Session.StartOrResume()
    local st = GetState()
    if not st then return end

    local now = GetTimeStamp()
    if st.status == "PAUSED" then
        if (st.elapsedSec or 0) >= MAX_SESSION_SECONDS then
            st.status = "ENDED"
        else
            st.status = "RUNNING"
            st.segmentStartTs = now
            st.lastHeartbeatTs = now
            SyncGroupAccountsAndParticipants()
        end
    elseif st.status == "IDLE" or st.status == "ENDED" then
        st.status = "RUNNING"
        st.elapsedSec = 0
        st.segmentStartTs = now
        st.lastHeartbeatTs = now
        st.totalGroupKills = 0
        st.apGained = 0
        st.victimCount = 0
        ZO_ClearTable(st.members)
        ZO_ClearTable(st.victims)
        SyncGroupAccountsAndParticipants()
    end

    UpdateSessionLoopState()
    Session.RefreshHUD()
    RefreshMenuUI(true)
end

function Session.Pause()
    local st = GetState()
    if not st or st.status ~= "RUNNING" then return end

    local now = GetTimeStamp()
    st.elapsedSec = GetCurrentElapsedSeconds()
    st.segmentStartTs = 0
    st.lastHeartbeatTs = now
    st.status = "PAUSED"

    UpdateSessionLoopState()
    Session.RefreshHUD()
    if S.statsOpen then Session.RefreshStatsPanel() end
    RefreshMenuUI(true)
end

function Session.End()
    local st = GetState()
    if not st or (st.status ~= "RUNNING" and st.status ~= "PAUSED") then return end

    local now = GetTimeStamp()
    if st.status == "RUNNING" then
        st.elapsedSec = GetCurrentElapsedSeconds()
    end
    st.segmentStartTs = 0
    st.lastHeartbeatTs = now
    st.status = "ENDED"

    UpdateSessionLoopState()
    Session.RefreshHUD()
    if S.statsOpen then Session.RefreshStatsPanel() end
    RefreshMenuUI(true)
end

function Session.Reset()
    local st = GetState()
    if not st then return end

    if S.statsOpen then
        Session.CloseStatsPanel()
    end

    st.status = "IDLE"
    st.elapsedSec = 0
    st.segmentStartTs = 0
    st.lastHeartbeatTs = 0
    st.totalGroupKills = 0
    st.apGained = 0
    st.victimCount = 0
    ZO_ClearTable(st.members)
    ZO_ClearTable(st.victims)
    ZO_ClearTable(S.reusableAccounts)
    ZO_ClearTable(S.reusableChars)
    ZO_ClearTable(S.reusableVictims)
    ZO_ClearTable(S.flatRows)
    S.flatRowCount = 0

    UpdateSessionLoopState()
    Session.RefreshHUD()
    RefreshMenuUI(true)
end

function Session.CanViewStats()
    local st = GetState()
    return st ~= nil and st.status ~= "IDLE"
end

-- Fenêtre latérale Gamepad native de confirmation du Reset (Croix/A = Valider, Rond/B = Annuler)
local function RegisterResetDialog()
    if ESO_Dialogs and ESO_Dialogs[RESET_DIALOG_NAME] then return end
    ZO_Dialogs_RegisterCustomDialog(RESET_DIALOG_NAME, {
        mustChoose = true,
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS.BASIC,
        },
        title = {
            text = S.STR.RESET_DIALOG_TITLE,
        },
        mainText = {
            text = function()
                return S.STR.RESET_DIALOG_BODY
            end,
        },
        buttons = {
            [1] = {
                text = SI_DIALOG_CONFIRM,
                callback = function()
                    Session.Reset()
                end,
            },
            [2] = {
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

function Session.RequestResetConfirmation()
    if not Session.CanViewStats() then return end
    if ZO_Dialogs_ShowGamepadDialog and (IsInGamepadPreferredMode() or (ZO_IsConsoleOrGameCoreUI and ZO_IsConsoleOrGameCoreUI())) then
        ZO_Dialogs_ShowGamepadDialog(RESET_DIALOG_NAME)
    else
        Session.Reset()
    end
end

-- ============================================================================
-- PETIT CADRE HUD À L'ÉCRAN (Même identité visuelle que les autres cadres)
-- ============================================================================

local function CreateSessionHUD()
    local wm = WINDOW_MANAGER
    local UI = AGT.Shared.UI
    local prefix = "AeternalGroupTools_SessionHUD"

    -- Fenêtre dédiée (reste visible même solo en Cyrodiil !)
    local root = wm:CreateTopLevelWindow(prefix .. "Root")
    root:SetAnchorFill()
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    root:SetDrawTier(DT_HIGH)
    S.hudRoot = root

    local container = wm:CreateControl(prefix .. "Container", root, CT_CONTROL)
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

    S.hudUI = {
        container = container,
        bg = bg,
        borderBarA = borderBarA,
        borderBarB = borderBarB,
        label = label,
        padL = 8,
        padR = 8,
        lastText = nil,
        lastStatusKey = nil,
        lastWidth = -1,
    }
end

function Session.ApplyHUDVisuals()
    local ui = S.hudUI
    local cfg = AGT.savedVars and AGT.savedVars.sessionHud
    if not ui or not cfg then return end

    local Shared = AGT.Shared
    local bgOpacity = (cfg.bgOpacity ~= nil) and cfg.bgOpacity or 0.9
    ui.bg:SetColor(0.04, 0.04, 0.05, bgOpacity)
    Shared.SetHiddenIfChanged(ui.bg, bgOpacity <= 0)

    local br, bg, bb, ba = Shared.GetRGBA(cfg.borderColor, 1.00, 0.35, 0.00, 1)
    local padL, padR = Shared.UI.ApplySideBorders(ui.container, ui.borderBarA, ui.borderBarB, cfg.borderPosition or "Left & Right", br, bg, bb, ba)
    ui.padL = padL
    ui.padR = padR

    ui.label:SetFont(Shared.BuildFontString(cfg.font, cfg.fontSize or 18, cfg.fontStyle))
    ui.label:ClearAnchors()
    ui.label:SetAnchor(CENTER, ui.container, CENTER, (padL - padR) * 0.5, 0)

    ui.container:ClearAnchors()
    ui.container:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x or 0, cfg.y or -580)
    ui.container:SetHeight(cfg.height or 28)

    ui.lastText = nil
    ui.lastStatusKey = nil
    ui.lastWidth = -1
    Session.RefreshHUD()
end

function Session.RefreshHUD()
    local ui = S.hudUI
    local cfg = AGT.savedVars and AGT.savedVars.sessionHud
    local st = GetState()
    if not ui or not cfg or not st then return end

    local Shared = AGT.Shared
    local isPreview = (AGT.previewMode == true)
    if not cfg.enabled or (st.status == "IDLE" and not isPreview) then
        Shared.SetHiddenIfChanged(ui.container, true)
        return
    end

    Shared.SetHiddenIfChanged(ui.container, false)

    local kills = (st.status == "IDLE" and isPreview) and 42 or (st.totalGroupKills or 0)
    local elapsed = (st.status == "IDLE" and isPreview) and 5055 or GetCurrentElapsedSeconds()
    local status = (st.status == "IDLE" and isPreview) and "RUNNING" or st.status
    local durStr = FormatDuration(elapsed)

    local text
    if status == "PAUSED" then
        text = string_format(S.STR.HUD_PAUSED, kills, durStr)
    elseif status == "ENDED" then
        text = string_format(S.STR.HUD_ENDED, kills, durStr)
    else
        text = string_format(S.STR.HUD_KILLS, kills, durStr)
    end

    if ui.lastText ~= text then
        ui.lastText = text
        ui.label:SetText(text)
        local newW = math_max(170, math_floor(ui.label:GetTextWidth() + ui.padL + ui.padR + 18))
        if ui.lastWidth ~= newW then
            ui.lastWidth = newW
            ui.container:SetWidth(newW)
        end
    end

    if ui.lastStatusKey ~= status then
        ui.lastStatusKey = status
        if status == "PAUSED" then
            ui.label:SetColor(1.00, 0.88, 0.20, 1)
        elseif status == "ENDED" then
            ui.label:SetColor(1.00, 0.55, 0.15, 1)
        else
            local tr, tg, tb, ta = Shared.GetRGBA(cfg.textColor, 1, 1, 1, 1)
            ui.label:SetColor(tr, tg, tb, ta)
        end
    end
end

-- ============================================================================
-- FENÊTRE GAMEPAD DES STATISTIQUES (Scène native GAMEPAD_DRIVEN_UI_WINDOW)
-- Pré-allouée : 14 lignes recyclées, Stick G + Stick D + L1/R1 + O/B
-- ============================================================================

local function SortAccountsDesc(a, b)
    local aKB, bKB = a.kb or 0, b.kb or 0
    if aKB ~= bKB then return aKB > bKB end
    local aD, bD = a.deaths or 0, b.deaths or 0
    if aD ~= bD then return aD < bD end
    local aG, bG = a.gems or 0, b.gems or 0
    if aG ~= bG then return aG > bG end
    return a.account < b.account
end

local function SortCharsDesc(a, b)
    local aKB, bKB = a.kb or 0, b.kb or 0
    if aKB ~= bKB then return aKB > bKB end
    local aD, bD = a.deaths or 0, b.deaths or 0
    if aD ~= bD then return aD < bD end
    return a.name < b.name
end

local function SortVictimsDesc(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.name < b.name
end

local function CreateStatsPanel()
    local wm = WINDOW_MANAGER
    local UI = AGT.Shared.UI
    local prefix = "AeternalGroupTools_StatsPanel"

    local win = wm:CreateTopLevelWindow(prefix)
    win:SetDimensions(1060, 650)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -25)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    win:SetHidden(true)
    S.statsWin = win

    UI.CreateOuterBlackFrame(wm, prefix, win)

    local bg = wm:CreateControl(prefix .. "BG", win, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetColor(0.04, 0.04, 0.05, 0.94)
    bg:SetDrawTier(DT_LOW)

    -- Bandeau accent fidèle à l'identité visuelle (#FF5900)
    local topAccent = wm:CreateControl(prefix .. "TopAccent", win, CT_TEXTURE)
    topAccent:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    topAccent:SetAnchor(TOPRIGHT, win, TOPRIGHT, 0, 4)
    topAccent:SetColor(1.00, 0.35, 0.00, 1)
    topAccent:SetDrawTier(DT_MEDIUM)

    local titleLabel = wm:CreateControl(prefix .. "Title", win, CT_LABEL)
    titleLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 24, 16)
    titleLabel:SetFont("$(GAMEPAD_BOLD_FONT)|28|outline")
    titleLabel:SetColor(1.00, 0.45, 0.05, 1)
    titleLabel:SetText(S.STR.PANEL_TITLE)

    local badgeLabel = wm:CreateControl(prefix .. "Badge", win, CT_LABEL)
    badgeLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -24, 18)
    badgeLabel:SetFont("$(GAMEPAD_BOLD_FONT)|22|outline")
    badgeLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    local summaryLabel = wm:CreateControl(prefix .. "Summary", win, CT_LABEL)
    summaryLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 24, 54)
    summaryLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -24, 54)
    summaryLabel:SetFont("$(GAMEPAD_MEDIUM_FONT)|20|outline")
    summaryLabel:SetColor(0.85, 0.85, 0.88, 1)

    -- Barre d'onglets (Alliés / Top 30 Victimes) avec icônes officielles PS5/Xbox
    local tab1BG = wm:CreateControl(prefix .. "Tab1BG", win, CT_TEXTURE)
    tab1BG:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 88)
    tab1BG:SetDimensions(505, 36)
    tab1BG:SetDrawTier(DT_MEDIUM)

    local tab1Label = wm:CreateControl(prefix .. "Tab1Lbl", tab1BG, CT_LABEL)
    tab1Label:SetAnchorFill()
    tab1Label:SetFont("$(GAMEPAD_BOLD_FONT)|20|outline")
    tab1Label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    tab1Label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tab1Label:SetText(S.STR.TAB_ALLIES)

    local tab2BG = wm:CreateControl(prefix .. "Tab2BG", win, CT_TEXTURE)
    tab2BG:SetAnchor(TOPRIGHT, win, TOPRIGHT, -20, 88)
    tab2BG:SetDimensions(505, 36)
    tab2BG:SetDrawTier(DT_MEDIUM)

    local tab2Label = wm:CreateControl(prefix .. "Tab2Lbl", tab2BG, CT_LABEL)
    tab2Label:SetAnchorFill()
    tab2Label:SetFont("$(GAMEPAD_BOLD_FONT)|20|outline")
    tab2Label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    tab2Label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tab2Label:SetText(S.STR.TAB_VICTIMS)

    -- En-tête des colonnes
    local headerBar = wm:CreateControl(prefix .. "ColHeaderBG", win, CT_TEXTURE)
    headerBar:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 132)
    headerBar:SetAnchor(TOPRIGHT, win, TOPRIGHT, -20, 162)
    headerBar:SetColor(0.10, 0.10, 0.13, 0.95)
    headerBar:SetDrawTier(DT_MEDIUM)

    local function MakeColHeader(name, x, w, align)
        local lbl = wm:CreateControl(prefix .. "H_" .. name, headerBar, CT_LABEL)
        lbl:SetAnchor(LEFT, headerBar, LEFT, x, 0)
        lbl:SetDimensions(w, 28)
        lbl:SetFont("$(GAMEPAD_BOLD_FONT)|18|outline")
        lbl:SetColor(0.95, 0.80, 0.25, 1)
        lbl:SetHorizontalAlignment(align)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        return lbl
    end

    local hCol1 = MakeColHeader("C1", 12, 500, TEXT_ALIGN_LEFT)
    local hCol2 = MakeColHeader("C2", 525, 110, TEXT_ALIGN_RIGHT)
    local hCol3 = MakeColHeader("C3", 645, 110, TEXT_ALIGN_RIGHT)
    local hCol4 = MakeColHeader("C4", 765, 110, TEXT_ALIGN_RIGHT)
    local hCol5 = MakeColHeader("C5", 885, 120, TEXT_ALIGN_RIGHT)

    -- Pool pré-alloué de 14 lignes réutilisables (zéro création pendant le scroll)
    local rows = {}
    local rowStartY = 166
    local rowH = 31

    for i = 1, VISIBLE_STATS_ROWS do
        local rPrefix = prefix .. "Row" .. i
        local row = wm:CreateControl(rPrefix, win, CT_CONTROL)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 20, rowStartY + ((i - 1) * rowH))
        row:SetDimensions(1020, rowH)
        row:SetHidden(true)

        local rBG = wm:CreateControl(rPrefix .. "BG", row, CT_TEXTURE)
        rBG:SetAnchorFill()
        rBG:SetDrawTier(DT_LOW)

        local icon = wm:CreateControl(rPrefix .. "Icon", row, CT_TEXTURE)
        icon:SetAnchor(LEFT, row, LEFT, 10, 0)
        icon:SetDimensions(22, 22)
        icon:SetDrawTier(DT_HIGH)

        local mainLbl = wm:CreateControl(rPrefix .. "Main", row, CT_LABEL)
        mainLbl:SetAnchor(LEFT, row, LEFT, 38, 0)
        mainLbl:SetDimensions(480, rowH)
        mainLbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        mainLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        mainLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        mainLbl:SetMaxLineCount(1)

        local function MakeCell(suffix, x, w)
            local lbl = wm:CreateControl(rPrefix .. suffix, row, CT_LABEL)
            lbl:SetAnchor(LEFT, row, LEFT, x, 0)
            lbl:SetDimensions(w, rowH)
            lbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            lbl:SetMaxLineCount(1)
            return lbl
        end

        rows[i] = {
            ctrl = row,
            bg = rBG,
            icon = icon,
            mainLbl = mainLbl,
            c2 = MakeCell("C2", 525, 110),
            c3 = MakeCell("C3", 645, 110),
            c4 = MakeCell("C4", 765, 110),
            c5 = MakeCell("C5", 885, 120),
        }
    end

    local emptyLabel = wm:CreateControl(prefix .. "Empty", win, CT_LABEL)
    emptyLabel:SetAnchor(CENTER, win, CENTER, 0, 40)
    emptyLabel:SetFont("$(GAMEPAD_MEDIUM_FONT)|22|outline")
    emptyLabel:SetColor(0.65, 0.65, 0.70, 1)
    emptyLabel:SetText(S.STR.NO_DATA)
    emptyLabel:SetHidden(true)

    local footerLabel = wm:CreateControl(prefix .. "Footer", win, CT_LABEL)
    footerLabel:SetAnchor(BOTTOM, win, BOTTOM, 0, -14)
    footerLabel:SetFont("$(GAMEPAD_MEDIUM_FONT)|17|outline")
    footerLabel:SetColor(0.80, 0.80, 0.85, 1)

    S.statsUI = {
        badgeLabel = badgeLabel,
        summaryLabel = summaryLabel,
        tab1BG = tab1BG,
        tab1Label = tab1Label,
        tab2BG = tab2BG,
        tab2Label = tab2Label,
        hCol1 = hCol1,
        hCol2 = hCol2,
        hCol3 = hCol3,
        hCol4 = hCol4,
        hCol5 = hCol5,
        rows = rows,
        emptyLabel = emptyLabel,
        footerLabel = footerLabel,
    }

    -- Vraie scène Gamepad UI native (bloque déplacements & sorts, active KEYBIND_STRIP)
    local fragment = ZO_FadeSceneFragment:New(win)
    local scene = ZO_Scene:New(STATS_SCENE_NAME, SCENE_MANAGER)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    end
    if MINIMIZE_CHAT_FRAGMENT then
        scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    end
    if GAMEPAD_MENU_SOUND_FRAGMENT then
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    end
    scene:AddFragment(fragment)

    S.keybindGroup = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = S.STR.KEY_TAB_ALLIES,
            keybind = "UI_SHORTCUT_LEFT_SHOULDER",
            callback = function()
                if S.activeTab ~= 1 then
                    S.activeTab = 1
                    S.scrollOffset = 1
                    PlaySound(SOUNDS.GAMEPAD_PAGE_BACK)
                    Session.RefreshStatsPanel()
                end
            end,
        },
        {
            name = S.STR.KEY_TAB_VICTIMS,
            keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
            callback = function()
                if S.activeTab ~= 2 then
                    S.activeTab = 2
                    S.scrollOffset = 1
                    PlaySound(SOUNDS.GAMEPAD_PAGE_FORWARD)
                    Session.RefreshStatsPanel()
                end
            end,
        },
    }

    if ZO_Gamepad_AddBackNavigationKeybindDescriptors then
        ZO_Gamepad_AddBackNavigationKeybindDescriptors(S.keybindGroup, GAME_NAVIGATION_TYPE_BUTTON, function()
            PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
            Session.CloseStatsPanel()
        end)
    else
        S.keybindGroup[#S.keybindGroup + 1] = KEYBIND_STRIP:GenerateGamepadBackButtonDescriptor(function()
            Session.CloseStatsPanel()
        end)
    end

    -- Navigation fluide : Stick gauche + Stick droit (ZO_DI_DPAD évité car privé sur console)
    S.inputHandler = {
        UpdateDirectionalInput = function()
            if not S.statsOpen or S.flatRowCount <= VISIBLE_STATS_ROWS then return end
            local _, yLeft = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
            local _, yRight = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
            local y = (math_abs(yRight) > math_abs(yLeft)) and yRight or yLeft

            if y > 0.35 or y < -0.35 then
                local nowMs = GetFrameTimeMilliseconds()
                if (nowMs - S.lastScrollMs) >= SCROLL_REPEAT_MS then
                    S.lastScrollMs = nowMs
                    local maxOffset = math_max(1, S.flatRowCount - VISIBLE_STATS_ROWS + 1)
                    if y > 0.35 and S.scrollOffset > 1 then
                        S.scrollOffset = S.scrollOffset - 1
                        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
                        Session.RenderStatsRows()
                    elseif y < -0.35 and S.scrollOffset < maxOffset then
                        S.scrollOffset = S.scrollOffset + 1
                        PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
                        Session.RenderStatsRows()
                    end
                end
            end
        end,
    }

    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWN then
            S.statsOpen = true
            Session.RefreshStatsPanel()
            KEYBIND_STRIP:AddKeybindButtonGroup(S.keybindGroup)
            DIRECTIONAL_INPUT:Activate(S.inputHandler, win)
        elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
            if S.statsOpen then
                S.statsOpen = false
                DIRECTIONAL_INPUT:Deactivate(S.inputHandler)
                KEYBIND_STRIP:RemoveKeybindButtonGroup(S.keybindGroup)
                ZO_ClearTable(S.reusableAccounts)
                ZO_ClearTable(S.reusableChars)
                ZO_ClearTable(S.reusableVictims)
            end
        end
    end)

    S.statsScene = scene
end

function Session.RefreshStatsHeaderOnly()
    local ui = S.statsUI
    local st = GetState()
    if not ui or not st then return end

    local memberCount = 0
    for _ in pairs(st.members) do
        memberCount = memberCount + 1
    end

    if st.status == "RUNNING" then
        ui.badgeLabel:SetText(S.STR.BADGE_RUNNING)
        ui.badgeLabel:SetColor(0.20, 1.00, 0.30, 1)
    elseif st.status == "PAUSED" then
        ui.badgeLabel:SetText(S.STR.BADGE_PAUSED)
        ui.badgeLabel:SetColor(1.00, 0.88, 0.20, 1)
    else
        ui.badgeLabel:SetText(S.STR.BADGE_ENDED)
        ui.badgeLabel:SetColor(1.00, 0.55, 0.15, 1)
    end

    ui.summaryLabel:SetText(string_format(
        S.STR.SUMMARY_LINE,
        st.totalGroupKills or 0,
        FormatDuration(GetCurrentElapsedSeconds()),
        FormatNumber(st.apGained or 0),
        memberCount
    ))
end

local function PushFlatRow(isSub, classId, text, c2, c3, c4, c5)
    S.flatRowCount = S.flatRowCount + 1
    local row = S.flatRows[S.flatRowCount]
    if not row then
        row = {}
        S.flatRows[S.flatRowCount] = row
    end
    row.isSub = isSub
    row.classId = classId or 0
    row.text = text or ""
    row.c2 = c2 or ""
    row.c3 = c3 or ""
    row.c4 = c4 or ""
    row.c5 = c5 or ""
end

local function RebuildFlatRows()
    local st = GetState()
    S.flatRowCount = 0
    if not st then return end

    if S.activeTab == 1 then
        -- Onglet 1 : Équipiers triés par Kills décroissants + sous-lignes si switch perso
        local accCount = 0
        for _, m in pairs(st.members) do
            accCount = accCount + 1
            S.reusableAccounts[accCount] = m
        end
        for i = accCount + 1, #S.reusableAccounts do
            S.reusableAccounts[i] = nil
        end
        table_sort(S.reusableAccounts, SortAccountsDesc)

        for i = 1, accCount do
            local m = S.reusableAccounts[i]
            local charCount = 0
            for _, c in pairs(m.chars) do
                charCount = charCount + 1
                S.reusableChars[charCount] = c
            end
            for j = charCount + 1, #S.reusableChars do
                S.reusableChars[j] = nil
            end
            table_sort(S.reusableChars, SortCharsDesc)

            if charCount <= 1 then
                local singleChar = S.reusableChars[1]
                local clsId = singleChar and singleChar.classId or 0
                local displayText = (singleChar and singleChar.name ~= "" and singleChar.name ~= m.account)
                    and string_format("%s  |cAAAAAA(%s)|r", m.account, singleChar.name)
                    or m.account
                PushFlatRow(false, clsId, displayText,
                    tostring(m.kb or 0), tostring(m.deaths or 0), tostring(m.gems or 0), tostring(m.ballistas or 0))
            else
                local headerText = string_format("%s  |cFFAA44%s|r", m.account, string_format(S.STR.CHARS_TAG, charCount))
                PushFlatRow(false, 0, headerText,
                    tostring(m.kb or 0), tostring(m.deaths or 0), tostring(m.gems or 0), tostring(m.ballistas or 0))
                for j = 1, charCount do
                    local c = S.reusableChars[j]
                    PushFlatRow(true, c.classId, c.name,
                        tostring(c.kb or 0), tostring(c.deaths or 0), tostring(c.gems or 0), tostring(c.ballistas or 0))
                end
            end
        end
    else
        -- Onglet 2 : Top 30 Victimes (vrais joueurs ennemis tués par le groupe uniquement)
        local vCount = 0
        for _, v in pairs(st.victims) do
            vCount = vCount + 1
            S.reusableVictims[vCount] = v
        end
        for i = vCount + 1, #S.reusableVictims do
            S.reusableVictims[i] = nil
        end
        table_sort(S.reusableVictims, SortVictimsDesc)

        local limit = math_min(MAX_TOP_VICTIMS, vCount)
        for i = 1, limit do
            local v = S.reusableVictims[i]
            local labelText = (v.lastChar and v.lastChar ~= "" and v.lastChar ~= v.name)
                and string_format("#%d  %s  |cAAAAAA(%s)|r", i, v.name, v.lastChar)
                or string_format("#%d  %s", i, v.name)
            PushFlatRow(false, v.classId, labelText, "", "", "", "x" .. tostring(v.count))
        end
    end
end

function Session.RenderStatsRows()
    local ui = S.statsUI
    if not ui then return end

    local Shared = AGT.Shared
    local CFG = Shared.CFG
    local total = S.flatRowCount
    local maxOffset = math_max(1, total - VISIBLE_STATS_ROWS + 1)
    if S.scrollOffset > maxOffset then S.scrollOffset = maxOffset end
    if S.scrollOffset < 1 then S.scrollOffset = 1 end

    Shared.SetHiddenIfChanged(ui.emptyLabel, total > 0)

    local fontMain = "$(GAMEPAD_BOLD_FONT)|18|outline"
    local fontSub = "$(GAMEPAD_MEDIUM_FONT)|15|outline"

    for i = 1, VISIBLE_STATS_ROWS do
        local rowUI = ui.rows[i]
        local dataIdx = S.scrollOffset + i - 1
        if dataIdx <= total then
            local data = S.flatRows[dataIdx]
            Shared.SetHiddenIfChanged(rowUI.ctrl, false)

            if data.isSub then
                rowUI.bg:SetColor(0.06, 0.06, 0.08, 0.72)
                rowUI.icon:ClearAnchors()
                rowUI.icon:SetAnchor(LEFT, rowUI.ctrl, LEFT, 32, 0)
                rowUI.icon:SetDimensions(17, 17)
                rowUI.mainLbl:ClearAnchors()
                rowUI.mainLbl:SetAnchor(LEFT, rowUI.ctrl, LEFT, 56, 0)
                rowUI.mainLbl:SetFont(fontSub)
                rowUI.mainLbl:SetColor(0.80, 0.85, 0.92, 1)
                rowUI.c2:SetFont(fontSub)
                rowUI.c3:SetFont(fontSub)
                rowUI.c4:SetFont(fontSub)
                rowUI.c5:SetFont(fontSub)
                rowUI.c2:SetColor(0.75, 0.95, 0.75, 0.95)
                rowUI.c3:SetColor(0.95, 0.65, 0.65, 0.90)
                rowUI.c4:SetColor(0.85, 0.70, 0.98, 0.95)
                rowUI.c5:SetColor(0.98, 0.80, 0.45, 0.95)
            else
                if (dataIdx % 2) == 1 then
                    rowUI.bg:SetColor(0.09, 0.09, 0.12, 0.85)
                else
                    rowUI.bg:SetColor(0.06, 0.06, 0.08, 0.85)
                end
                rowUI.icon:ClearAnchors()
                rowUI.icon:SetAnchor(LEFT, rowUI.ctrl, LEFT, 10, 0)
                rowUI.icon:SetDimensions(22, 22)
                rowUI.mainLbl:ClearAnchors()
                rowUI.mainLbl:SetAnchor(LEFT, rowUI.ctrl, LEFT, 38, 0)
                rowUI.mainLbl:SetFont(fontMain)
                rowUI.mainLbl:SetColor(1, 1, 1, 1)
                rowUI.c2:SetFont(fontMain)
                rowUI.c3:SetFont(fontMain)
                rowUI.c4:SetFont(fontMain)
                rowUI.c5:SetFont(fontMain)
                rowUI.c2:SetColor(0.25, 1.00, 0.35, 1)
                rowUI.c3:SetColor(1.00, 0.35, 0.35, 1)
                rowUI.c4:SetColor(0.85, 0.50, 1.00, 1)
                rowUI.c5:SetColor(1.00, 0.75, 0.20, 1)
            end

            local classTex = CFG.CLASS_ICONS[data.classId]
            if classTex and classTex ~= CFG.TEX_BLANK then
                rowUI.icon:SetTexture(classTex)
                Shared.SetHiddenIfChanged(rowUI.icon, false)
            else
                Shared.SetHiddenIfChanged(rowUI.icon, true)
            end

            rowUI.mainLbl:SetText(data.text)
            rowUI.c2:SetText(data.c2)
            rowUI.c3:SetText(data.c3)
            rowUI.c4:SetText(data.c4)
            rowUI.c5:SetText(data.c5)
        else
            Shared.SetHiddenIfChanged(rowUI.ctrl, true)
        end
    end

    if total > 0 then
        local lastShown = math_min(total, S.scrollOffset + VISIBLE_STATS_ROWS - 1)
        ui.footerLabel:SetText(string_format(S.STR.SCROLL_HINT, S.scrollOffset, lastShown, total))
    else
        ui.footerLabel:SetText("")
    end
end

function Session.RefreshStatsPanel()
    local ui = S.statsUI
    if not ui then return end

    Session.RefreshStatsHeaderOnly()

    if S.activeTab == 1 then
        ui.tab1BG:SetColor(1.00, 0.35, 0.00, 0.90)
        ui.tab1Label:SetColor(1, 1, 1, 1)
        ui.tab2BG:SetColor(0.12, 0.12, 0.15, 0.90)
        ui.tab2Label:SetColor(0.70, 0.70, 0.75, 1)
        ui.hCol1:SetText(S.STR.COL_PLAYER)
        ui.hCol2:SetText(S.STR.COL_KILLS)
        ui.hCol3:SetText(S.STR.COL_DEATHS)
        ui.hCol4:SetText(S.STR.COL_GEMS)
        ui.hCol5:SetText(S.STR.COL_BALLISTAS)
    else
        ui.tab1BG:SetColor(0.12, 0.12, 0.15, 0.90)
        ui.tab1Label:SetColor(0.70, 0.70, 0.75, 1)
        ui.tab2BG:SetColor(1.00, 0.35, 0.00, 0.90)
        ui.tab2Label:SetColor(1, 1, 1, 1)
        ui.hCol1:SetText(S.STR.COL_ENEMY)
        ui.hCol2:SetText("")
        ui.hCol3:SetText("")
        ui.hCol4:SetText("")
        ui.hCol5:SetText(S.STR.COL_COUNT)
    end

    RebuildFlatRows()
    Session.RenderStatsRows()
end

function Session.OpenStatsPanel()
    if not Session.CanViewStats() then return end
    if not S.statsScene then
        CreateStatsPanel()
    end
    if not S.statsScene then return end
    S.scrollOffset = 1
    SCENE_MANAGER:Push(STATS_SCENE_NAME)
end

function Session.CloseStatsPanel()
    if S.statsOpen then
        SCENE_MANAGER:HideCurrentScene()
    end
end

-- ============================================================================
-- SUBMENU LAM2 / LHAS (Tout en bas des réglages) + COMMANDES SLASH
-- ============================================================================

GetLAMStatusText = function()
    local st = GetState()
    if not st or st.status == "IDLE" then
        return S.STR.STATUS_IDLE
    end
    local kills = st.totalGroupKills or 0
    local dur = FormatDuration(GetCurrentElapsedSeconds())
    local ap = FormatNumber(st.apGained or 0)
    if st.status == "RUNNING" then
        return string_format(S.STR.STATUS_RUNNING, kills, dur, ap)
    elseif st.status == "PAUSED" then
        return string_format(S.STR.STATUS_PAUSED, kills, dur, ap)
    end
    return string_format(S.STR.STATUS_ENDED, kills, dur, ap)
end

function Session.BuildLAMSubmenu()
    local Shared = AGT.Shared
    local T = Shared.T
    local CFG = Shared.CFG
    local sv = AGT.savedVars

    return {
        type = "submenu",
        name = T("Outing / Session Tracker (Kills, Gems, Ballistas, AP)", "Suivi de sortie (Kills, Pierres, Balistes, AP)"),
        controls = {
            {
                type = "description",
                title = S.STR.STATUS_TITLE,
                text = GetLAMStatusText,
            },
            {
                type = "button",
                name = T("|c33FF44Start / Resume Outing|r", "|c33FF44Démarrer / Reprendre la sortie|r"),
                tooltip = T(
                    "Starts a new outing (or resumes if paused). Account-wide, survives /reloadui and character switches (12h max, auto-ends after 1h offline).",
                    "Démarre une nouvelle sortie (ou reprend si en pause). Commun à tout le compte, survit au /reloadui et au changement de perso (12h max, clôture auto après 1h hors ligne)."
                ),
                disabled = function()
                    local st = GetState()
                    return st ~= nil and st.status == "RUNNING"
                end,
                func = function() Session.StartOrResume() end,
            },
            {
                type = "button",
                name = T("|cFFDD22Pause Outing|r", "|cFFDD22Mettre en pause|r"),
                tooltip = T(
                    "Pauses the timer and stops counting kills, deaths, soul gems, ballistas, and AP until resumed.",
                    "Met le chronomètre en pause et interrompt le comptage des kills, morts, pierres d'âme, balistes et AP."
                ),
                disabled = function()
                    local st = GetState()
                    return not st or st.status ~= "RUNNING"
                end,
                func = function() Session.Pause() end,
            },
            {
                type = "button",
                name = T("|cFF8822End Outing|r", "|cFF8822Terminer la sortie|r"),
                tooltip = T(
                    "Freezes the timer and stops recording stats. The summary remains viewable until you Reset.",
                    "Arrête définitivement le chronomètre et les compteurs. Le résumé reste consultable jusqu'au Reset."
                ),
                disabled = function()
                    local st = GetState()
                    return not st or (st.status ~= "RUNNING" and st.status ~= "PAUSED")
                end,
                func = function() Session.End() end,
            },
            {
                type = "button",
                name = T("View Outing Stats (Allies & Top 30 Victims)", "Afficher les stats de la sortie (Alliés & Top 30)"),
                tooltip = S.STR.VIEW_BTN_TOOLTIP,
                disabled = function() return not Session.CanViewStats() end,
                func = function() Session.OpenStatsPanel() end,
            },
            {
                type = "button",
                name = T("|cFF3333Reset Outing|r", "|cFF3333Réinitialiser la sortie (Reset)|r"),
                tooltip = string_format(
                    T("Opens a confirmation window (%s Confirm / %s Cancel) to erase all outing stats across all characters.",
                      "Ouvre une fenêtre de confirmation (%s Valider / %s Annuler) pour effacer les stats de sortie sur tous vos personnages."),
                    S.ICONS.confirm, S.ICONS.back
                ),
                disabled = function() return not Session.CanViewStats() end,
                func = function() Session.RequestResetConfirmation() end,
            },
            { type = "header", name = T("On-Screen Kills & Timer Frame", "Cadre HUD Kills & Chronomètre") },
            {
                type = "checkbox",
                name = T("Show On-Screen Outing Frame", "Afficher le cadre HUD de sortie"),
                getFunc = function() return sv.sessionHud.enabled end,
                setFunc = function(v) sv.sessionHud.enabled = v; Session.RefreshHUD() end,
            },
            {
                type = "slider", name = T("Position X", "Position X"), min = -1500, max = 1500, step = 5,
                getFunc = function() return sv.sessionHud.x end,
                setFunc = function(v) sv.sessionHud.x = v; Session.ApplyHUDVisuals() end,
            },
            {
                type = "slider", name = T("Position Y", "Position Y"), min = -1000, max = 1000, step = 5,
                getFunc = function() return sv.sessionHud.y end,
                setFunc = function(v) sv.sessionHud.y = v; Session.ApplyHUDVisuals() end,
            },
            {
                type = "slider", name = T("Height", "Hauteur"), min = 22, max = 64, step = 2,
                getFunc = function() return sv.sessionHud.height end,
                setFunc = function(v) sv.sessionHud.height = v; Session.ApplyHUDVisuals() end,
            },
            {
                type = "slider", name = T("Background Opacity", "Opacité du fond"), min = 0, max = 1, step = 0.1, decimals = 1,
                getFunc = function() return sv.sessionHud.bgOpacity end,
                setFunc = function(v)
                    sv.sessionHud.bgOpacity = math_floor(v * 10 + 0.5) / 10
                    Session.ApplyHUDVisuals()
                end,
            },
            {
                type = "dropdown", name = T("Border Position", "Position de la bordure"), choices = CFG.borderPosMap.choices,
                getFunc = function() return CFG.borderPosMap.toLabel[sv.sessionHud.borderPosition] or CFG.borderPosMap.choices[3] end,
                setFunc = function(lbl) sv.sessionHud.borderPosition = CFG.borderPosMap.toValue[lbl] or "Left & Right"; Session.ApplyHUDVisuals() end,
            },
            {
                type = "colorpicker", name = T("Border Color", "Couleur de la bordure"),
                getFunc = function() return Shared.GetRGBA(sv.sessionHud.borderColor, 1.00, 0.35, 0.00, 1) end,
                setFunc = function(r, g, b, a) Shared.SetColorInPlace(sv.sessionHud, "borderColor", r, g, b, a); Session.ApplyHUDVisuals() end,
            },
            {
                type = "dropdown", name = T("Font Family", "Police"), choices = CFG.fontMap.choices,
                getFunc = function() return CFG.fontMap.toLabel[sv.sessionHud.font] or CFG.fontMap.choices[2] end,
                setFunc = function(lbl) sv.sessionHud.font = CFG.fontMap.toValue[lbl] or "Gamepad Bold"; Session.ApplyHUDVisuals() end,
            },
            {
                type = "dropdown", name = T("Font Style", "Style de police"), choices = CFG.styleMap.choices,
                getFunc = function() return CFG.styleMap.toLabel[sv.sessionHud.fontStyle] or CFG.styleMap.choices[1] end,
                setFunc = function(lbl) sv.sessionHud.fontStyle = CFG.styleMap.toValue[lbl] or "Outline"; Session.ApplyHUDVisuals() end,
            },
            {
                type = "slider", name = T("Font Size", "Taille de police"), min = 10, max = 32, step = 1,
                getFunc = function() return sv.sessionHud.fontSize end,
                setFunc = function(v) sv.sessionHud.fontSize = v; Session.ApplyHUDVisuals() end,
            },
            {
                type = "colorpicker", name = T("Font Color", "Couleur de police"),
                getFunc = function() return Shared.GetRGBA(sv.sessionHud.textColor, 1, 1, 1, 1) end,
                setFunc = function(r, g, b, a) Shared.SetColorInPlace(sv.sessionHud, "textColor", r, g, b, a); Session.ApplyHUDVisuals() end,
            },
        },
    }
end

local function OnSlashCommand(arg)
    local cmd = (arg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "start" or cmd == "resume" then
        Session.StartOrResume()
    elseif cmd == "pause" then
        Session.Pause()
    elseif cmd == "stop" or cmd == "end" then
        Session.End()
    elseif cmd == "reset" then
        Session.RequestResetConfirmation()
    elseif cmd == "stats" or cmd == "" then
        if Session.CanViewStats() then
            Session.OpenStatsPanel()
        end
    end
end

-- ============================================================================
-- HOOKS APPELÉS PAR AeternalGroupTools.lua & INITIALISATION
-- ============================================================================

function Session.OnVisibilityChanged(hideHud)
    if S.hudRoot and AGT.Shared then
        AGT.Shared.SetHiddenIfChanged(S.hudRoot, hideHud)
    end
    Session.RefreshHUD()
end

function Session.OnGroupRosterUpdated()
    SyncGroupAccountsAndParticipants()
    if IsUnitGrouped("player") then
        QueueBroadcastStats()
    end
end

function Session.OnPlayerActivated()
    S.playerReady = true
    ClearAllTempCaches()
    CheckTimeoutAndOfflineLimits()
    ScanBackpackTrackedItems()
    SyncGroupAccountsAndParticipants()
    Session.RefreshHUD()
    if IsUnitGrouped("player") then
        QueueBroadcastStats()
    end
end

function Session.Init()
    if S.initialized then return end
    S.initialized = true

    RefreshPlayerAccount()
    InitStrings()
    RegisterResetDialog()
    CheckTimeoutAndOfflineLimits()
    CreateSessionHUD()
    --CreateStatsPanel()                    -- Désactivé pour le moment, on le créer au démarrage
    Session.ApplyHUDVisuals()
    SetupSessionProtocol()
    ScanBackpackTrackedItems()
    SyncGroupAccountsAndParticipants()
    UpdateSessionLoopState()

    -- Kills & Top 30 : Kill Feed JcJ natif (100% joueurs réels, 0 garde, 0 alloc hors groupe)
    EVENT_MANAGER:RegisterForEvent(NS .. "_KillFeed", EVENT_PVP_KILL_FEED_DEATH, OnPvPKillFeedDeath)

    -- Mort locale (solo + secours si groupé, dédupliqué sur 2s avec OnGroupMemberDied)
    EVENT_MANAGER:RegisterForEvent(NS .. "_Dead", EVENT_PLAYER_DEAD, OnPlayerDead)

    -- Cache plat des classes ennemies (uniquement joueurs hostiles quand une sortie tourne)
    EVENT_MANAGER:RegisterForEvent(NS .. "_Reticle", EVENT_RETICLE_TARGET_CHANGED, OnReticleTargetChanged)

    -- Pierres d'âme (en combat) + Balistes normales (Cyrodiil) via BAG_BACKPACK filtré C++
    EVENT_MANAGER:RegisterForEvent(NS .. "_BagSlot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBackpackSlotUpdate)
    EVENT_MANAGER:AddFilterForEvent(NS .. "_BagSlot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_ID_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(NS .. "_BagFull", EVENT_INVENTORY_FULL_UPDATE, ScanBackpackTrackedItems)

    -- Points d'Alliance (gains locaux uniquement, hors init perso / banque / courrier)
    EVENT_MANAGER:RegisterForEvent(NS .. "_AP", EVENT_CURRENCY_UPDATE, OnCurrencyUpdate)

    SLASH_COMMANDS["/agt"] = OnSlashCommand
end