-- ============================================================================
-- Aeternal Group Tools — Module Inspecteur de Build (Leads Æternal uniquement)
-- Transfert hors combat via 4 petits protocoles LibGroupBroadcast (246..243)
-- + requête ciblée (247). Accès strict rangs 1 et 2 d'"Æternal" (0 boucle).
-- Création paresseuse de l'UI à la 1re ouverture pour préserver la RAM Lua.
-- ============================================================================

local AGT = _G.AeternalGroupTools
if not AGT then return end

local Inspect = {}
AGT.Inspect = Inspect

-- Identifiants et configuration d'accès
local ALLOWED_GUILD_NAME = "Æternal"
local MAX_ALLOWED_RANK_INDEX = 2 -- Rangs 1 (Lead) et 2 (CoLead)

local PROTOCOL_ID_REQ = 247
local PROTOCOL_ID_P1  = 246 -- Profil, Mundus, Nourriture, Lignes & Maîtrises (15 octets = 1 trame)
local PROTOCOL_ID_P2  = 245 -- 12 Points de Champion (16 octets = 1 trame)
local PROTOCOL_ID_P3  = 244 -- 12 Sorts + Scripts d'Écriture
local PROTOCOL_ID_P4  = 243 -- 14 Pièces d'équipement
local INSPECT_SCENE_NAME = "AeternalGroupToolsInspectScene"

local NUM_GEAR_SLOTS     = 14
local NUM_BAR_SLOTS      = 6
local NUM_CP_SLOTS       = 12
local MAX_CLASS_LINES    = 3
local MAX_MASTERIES      = 2
local MAX_OVERVIEW_LINES = 5
local MAX_SCRIBED_ROWS   = 6
local STICK_REPEAT_MS    = 220

-- Emplacements d'équipement suivis (14 pièces)
local EQUIP_SLOTS = {
    EQUIP_SLOT_HEAD,
    EQUIP_SLOT_SHOULDERS,
    EQUIP_SLOT_CHEST,
    EQUIP_SLOT_HAND,
    EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS,
    EQUIP_SLOT_FEET,
    EQUIP_SLOT_NECK,
    EQUIP_SLOT_RING1,
    EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND,
    EQUIP_SLOT_OFF_HAND,
    EQUIP_SLOT_BACKUP_MAIN,
    EQUIP_SLOT_BACKUP_OFF,
}

-- Emplacements d'action (compétences 1..5 + Ultime)
local BAR_SLOT_INDICES = { 3, 4, 5, 6, 7, 8 }

-- Couleurs de qualité d'équipement (Blanc / Vert / Bleu / Violet / Or / Mythique)
local QUALITY_COLORS = {
    [1] = { 0.90, 0.90, 0.90 },
    [2] = { 0.18, 0.77, 0.05 },
    [3] = { 0.23, 0.57, 1.00 },
    [4] = { 0.63, 0.18, 0.97 },
    [5] = { 0.92, 0.80, 0.12 },
    [6] = { 1.00, 0.45, 0.05 },
}

-- Liste indexée des 13 Pierres de Mundus (encodée sur 4 bits = 0..13)
local MUNDUS_LIST = {
    13940, 13943, 13974, 13975, 13976, 13977, 13978,
    13979, 13980, 13981, 13982, 13984, 13985,
}
local MUNDUS_TO_IDX = {}
for i = 1, #MUNDUS_LIST do
    MUNDUS_TO_IDX[MUNDUS_LIST[i]] = i
end

-- Liste indexée des 92 buffs Nourriture / Boisson (encodée sur 7 bits = 0..92)
local FOOD_DRINK_LIST = {
    -- Boissons
    61322, 61325, 61328, 61335, 61340, 61345, 61350, 66125, 66132, 66137,
    66141, 66586, 66590, 66594, 68416, 72816, 72965, 72968, 72971, 84700,
    84704, 84720, 84731, 84732, 84733, 84735, 85497, 86559, 86560, 86673,
    86674, 86677, 86678, 86746, 86747, 86791, 89957, 92433, 92476, 100488,
    127531, 127572, 148633,
    -- Nourritures
    17407, 17577, 17581, 17608, 17614, 61218, 61255, 61257, 61259, 61260,
    61261, 61294, 66128, 66130, 66551, 66568, 66576, 68411, 72819, 72822,
    72824, 72956, 72959, 72961, 84678, 84681, 84709, 84725, 84736, 85484,
    86749, 86787, 86789, 89955, 89971, 92435, 92437, 92474, 92477, 100498,
    100502, 107748, 107789, 127537, 127578, 127596, 127619, 127736, 267468,
}
local FOOD_TO_IDX = {}
for i = 1, #FOOD_DRINK_LIST do
    FOOD_TO_IDX[FOOD_DRINK_LIST[i]] = i
end

-- Raccourcis locaux
local string_format = string.format
local string_lower = string.lower
local pairs = pairs
local pcall = pcall
local tostring = tostring

local GetNumGuilds = GetNumGuilds
local GetGuildId = GetGuildId
local GetGuildName = GetGuildName
local GetNumGuildMembers = GetNumGuildMembers
local GetGuildMemberInfo = GetGuildMemberInfo
local GetUnitDisplayName = GetUnitDisplayName
local GetUnitName = GetUnitName
local GetUnitClassId = GetUnitClassId
local GetUnitRaceId = GetUnitRaceId
local GetRaceName = GetRaceName
local GetClassName = GetClassName
local GetAttributeSpentPoints = GetAttributeSpentPoints
local GetNumBuffs = GetNumBuffs
local GetUnitBuffInfo = GetUnitBuffInfo
local GetAbilityName = GetAbilityName
local GetAbilityIcon = GetAbilityIcon
local GetSlotType = GetSlotType
local GetSlotBoundId = GetSlotBoundId
local GetItemLink = GetItemLink
local GetItemId = GetItemId
local GetItemLinkName = GetItemLinkName
local GetItemLinkIcon = GetItemLinkIcon
local GetItemLinkSetInfo = GetItemLinkSetInfo
local GetItemLinkArmorType = GetItemLinkArmorType
local GetItemLinkWeaponType = GetItemLinkWeaponType
local GetItemLinkTraitType = GetItemLinkTraitType
local GetItemLinkFunctionalQuality = GetItemLinkFunctionalQuality
local GetItemLinkFinalEnchantId = GetItemLinkFinalEnchantId
local GetEnchantSearchCategoryType = GetEnchantSearchCategoryType
local GetChampionSkillName = GetChampionSkillName
local GetRequiredChampionDisciplineIdForSlot = GetRequiredChampionDisciplineIdForSlot
local GetChampionDisciplineName = GetChampionDisciplineName
local GetSkillLineNameById = GetSkillLineNameById
local GetCraftedAbilityDisplayName = GetCraftedAbilityDisplayName
local GetCraftedAbilityScriptDisplayName = GetCraftedAbilityScriptDisplayName
local GetAbilityIdForCraftedAbilityId = GetAbilityIdForCraftedAbilityId
local DoesUnitExist = DoesUnitExist
local AreUnitsEqual = AreUnitsEqual
local IsUnitGrouped = IsUnitGrouped
local IsUnitInCombat = IsUnitInCombat
local GetFrameTimeMilliseconds = GetFrameTimeMilliseconds
local GetString = GetString

-- État interne du module (UI créée uniquement à la 1re ouverture chez les Leads)
local S = {
    initialized = false,
    canInspect = false,
    reqProto = nil,
    p1Proto = nil,
    p2Proto = nil,
    p3Proto = nil,
    p4Proto = nil,
    scene = nil,
    win = nil,
    ui = nil,
    isOpen = false,
    activeTab = 1,          -- 1 = Overview, 2 = Gear, 3 = Skills & Scribing
    selectedIdx = 1,
    rosterList = {},
    rosterCount = 0,
    buildCache = {},        -- [normAccount] = buildData
    pendingNorm = nil,
    lastError = nil,
    lastStickMs = 0,
    keybindGroup = nil,
    inputHandler = nil,
    reusableReqPayload = { targetAccount = "" },
    STR = nil,
    SLOT_LABELS = nil,
}

-- ============================================================================
-- NORMALISATION DES COMPTES & VÉRIFICATION GUILDE "Æternal" RANGS 1 & 2
-- ============================================================================

local function NormalizeAccount(name)
    if not name or name == "" then return "" end
    return string_lower(name:gsub("^@", ""))
end

local function FindAllowedGuildId()
    local numGuilds = GetNumGuilds() or 0
    for i = 1, numGuilds do
        local guildId = GetGuildId(i)
        if guildId and GetGuildName(guildId) == ALLOWED_GUILD_NAME then
            return guildId
        end
    end
    return nil
end

local function IsAccountAuthorizedLead(accountName)
    local targetNorm = NormalizeAccount(accountName)
    if targetNorm == "" then return false end
    local guildId = FindAllowedGuildId()
    if not guildId then return false end

    local numMembers = GetNumGuildMembers(guildId) or 0
    for i = 1, numMembers do
        local memberName, _, rankIndex = GetGuildMemberInfo(guildId, i)
        if NormalizeAccount(memberName) == targetNorm then
            return (rankIndex ~= nil and rankIndex >= 1 and rankIndex <= MAX_ALLOWED_RANK_INDEX)
        end
    end
    return false
end

-- ============================================================================
-- UTILITAIRES DE FORMATAGE ET CHAÎNES BILINGUES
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

local function CleanText(raw)
    if not raw or raw == "" then return "" end
    return zo_strformat("<<1>>", raw)
end

local function InitStrings()
    local T = AGT.Shared.T
    local icoLB   = FormatGamepadIcon(KEY_GAMEPAD_LEFT_SHOULDER, 26, "[L1/LB]")
    local icoRB   = FormatGamepadIcon(KEY_GAMEPAD_RIGHT_SHOULDER, 26, "[R1/RB]")
    local icoLStk = FormatGamepadIcon(KEY_GAMEPAD_LEFT_STICK, 24, "[L]")
    local icoConf = FormatGamepadIcon(KEY_GAMEPAD_BUTTON_1, 24, "[X/A]")
    local icoBack = FormatGamepadIcon(KEY_GAMEPAD_BUTTON_2, 24, "[O/B]")

    S.STR = {
        TITLE           = T("ÆTERNAL BUILD INSPECTOR", "INSPECTEUR DE BUILD ÆTERNAL"),
        TAB_OVERVIEW    = T("Overview & CP", "Résumé & CP"),
        TAB_GEAR        = T("Equipped Gear", "Équipement"),
        TAB_SKILLS      = T("Skills & Scribing", "Compétences & Écriture"),
        SUBMENU_NAME    = T("|cFF5900Æternal Build Inspector (Leads)|r", "|cFF5900Inspecteur de build Æternal (Leads)|r"),
        SUBMENU_DESC    = T(
            "Inspects the full build (sets, traits, enchants, skills, Scribing scripts, class lines & masteries, CP, Mundus, food) of any group member on demand out of combat.",
            "Inspecte le build complet (sets, traits, enchants, sorts, scripts d'Écriture, lignes et maîtrises de classe, CP, Mundus, nourriture) de n'importe quel membre du groupe sur demande, hors combat."
        ),
        BTN_OPEN        = T("Open Build Inspector", "Ouvrir l'inspecteur de build"),
        BTN_OPEN_TIP    = string_format(
            T("Opens the Gamepad build inspector (%s select ally, %s request build, %s%s switch tabs, %s close). Out of combat only.",
              "Ouvre l'inspecteur de build Gamepad (%s choisir l'allié, %s demander le build, %s%s changer d'onglet, %s fermer). Hors combat uniquement."),
            icoLStk, icoConf, icoLB, icoRB, icoBack
        ),
        KEY_REQUEST     = T("Inspect / Refresh", "Inspecter / Actualiser"),
        KEY_PREV_TAB    = T("Prev Tab", "Onglet préc."),
        KEY_NEXT_TAB    = T("Next Tab", "Onglet suiv."),
        STATUS_READY    = string_format(T("Press %s to request build", "Appuyez sur %s pour demander le build"), icoConf),
        STATUS_SENT     = T("|cFFDD22Request sent (%d/4)...|r", "|cFFDD22Requête envoyée (%d/4)...|r"),
        STATUS_COMBAT   = T("|cFF4444In Combat (request locked)|r", "|cFF4444En combat (requête bloquée)|r"),
        STATUS_LOADED   = T("|c33FF44Build loaded (4/4)|r", "|c33FF44Build chargé (4/4)|r"),
        SEC_PROFILE     = T("CHARACTER PROFILE", "PROFIL DU PERSONNAGE"),
        SEC_CLASS_LINES = T("CLASS LINES & MASTERIES", "LIGNES & MAÎTRISES DE CLASSE"),
        SEC_ATTRS       = T("ATTRIBUTES", "ATTRIBUTS"),
        SEC_MUNDUS      = T("MUNDUS STONE", "PIERRE DE MUNDUS"),
        SEC_FOOD        = T("FOOD / DRINK", "NOURRITURE / BOISSON"),
        SEC_CP          = T("SLOTTED CHAMPION POINTS", "POINTS DE CHAMPION ÉQUIPÉS"),
        COL_SLOT        = T("Slot", "Empl."),
        COL_ITEM        = T("Set / Item", "Set / Objet"),
        COL_WEIGHT      = T("Weight / Type", "Poids / Type"),
        COL_TRAIT       = T("Trait", "Trait"),
        COL_ENCHANT     = T("Enchant", "Enchant."),
        FRONT_BAR       = T("FRONT BAR", "BARRE PRINCIPALE"),
        BACK_BAR        = T("BACK BAR", "BARRE SECONDAIRE"),
        SCRIBED_HDR     = T("SCRIBED SKILLS & SCRIPTS", "SORTS D'ÉCRITURE & SCRIPTS"),
        NO_SCRIBED      = T("No scribed skills equipped on action bars.", "Aucun sort d'Écriture équipé sur les barres."),
        NONE            = T("None", "Aucun"),
        EMPTY_SLOT      = T("Empty", "Vide"),
        LOADING_TAB     = T("|cFFDD22Loading this section...|r", "|cFFDD22Chargement de cette section...|r"),
        FOOTER_HINT     = string_format(
            T("%s Left/Right: Select Ally   |   %s Inspect   |   %s%s Tabs   |   %s Close",
              "%s Gauche/Droite : Allié   |   %s Inspecter   |   %s%s Onglets   |   %s Fermer"),
            icoLStk, icoConf, icoLB, icoRB, icoBack
        ),
        ATTR_FORMAT     = T("|c4499FFMag: %d|r   |   |cFF5555HP: %d|r   |   |c44DD55Stam: %d|r",
                            "|c4499FFMagie : %d|r   |   |cFF5555Vie : %d|r   |   |c44DD55Vig : %d|r"),
    }

    S.SLOT_LABELS = {
        [1]  = T("Head", "Tête"),
        [2]  = T("Shoulders", "Épaules"),
        [3]  = T("Chest", "Torse"),
        [4]  = T("Hands", "Mains"),
        [5]  = T("Waist", "Taille"),
        [6]  = T("Legs", "Jambes"),
        [7]  = T("Feet", "Pieds"),
        [8]  = T("Neck", "Cou"),
        [9]  = T("Ring 1", "Anneau 1"),
        [10] = T("Ring 2", "Anneau 2"),
        [11] = T("Main Hand", "Main 1"),
        [12] = T("Off Hand", "Main 2"),
        [13] = T("Back Main", "Sec. 1"),
        [14] = T("Back Off", "Sec. 2"),
    }
end

-- ============================================================================
-- COLLECTE DU BUILD LOCAL EN 4 PETITS PAQUETS COMPACTS (Hors combat)
-- ============================================================================

local function CollectBuildPart1()
    local m1Idx, m2Idx, foodIdx = 0, 0, 0
    local numBuffs = GetNumBuffs("player") or 0
    for i = 1, numBuffs do
        local _, _, _, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if abilityId and abilityId > 0 then
            if foodIdx == 0 and FOOD_TO_IDX[abilityId] then
                foodIdx = FOOD_TO_IDX[abilityId]
            elseif MUNDUS_TO_IDX[abilityId] then
                local idx = MUNDUS_TO_IDX[abilityId]
                if m1Idx == 0 then
                    m1Idx = idx
                elseif m2Idx == 0 and idx ~= m1Idx then
                    m2Idx = idx
                end
            end
        end
    end

    local cl1, cl2, cl3 = 0, 0, 0
    local cm1, cm2 = 0, 0
    if SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER.GetSkillTypeData then
        local skillTypeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
        if skillTypeData and skillTypeData.SkillLineIterator and ZO_SkillLineData and ZO_SkillLineData.IsActive then
            for _, skillLineData in skillTypeData:SkillLineIterator({ ZO_SkillLineData.IsActive }) do
                if skillLineData.IsClassMastery and skillLineData:IsClassMastery() then
                    if skillLineData.SkillIterator then
                        for _, skillData in skillLineData:SkillIterator() do
                            if skillData:IsPurchased() then
                                local progData = skillData:GetCurrentProgressionData()
                                local abId = progData and progData:GetAbilityId() or 0
                                if abId > 0 then
                                    if cm1 == 0 then cm1 = abId
                                    elseif cm2 == 0 then cm2 = abId end
                                end
                            end
                        end
                    end
                else
                    local lineId = skillLineData:GetId() or 0
                    if lineId > 0 then
                        if cl1 == 0 then cl1 = lineId
                        elseif cl2 == 0 then cl2 = lineId
                        elseif cl3 == 0 then cl3 = lineId end
                    end
                end
            end
        end
    end

    return {
        raceId   = GetUnitRaceId("player") or 0,
        classId  = GetUnitClassId("player") or 0,
        attrMag  = GetAttributeSpentPoints(ATTRIBUTE_MAGICKA) or 0,
        attrHp   = GetAttributeSpentPoints(ATTRIBUTE_HEALTH) or 0,
        attrStam = GetAttributeSpentPoints(ATTRIBUTE_STAMINA) or 0,
        m1Idx    = m1Idx,
        m2Idx    = m2Idx,
        foodIdx  = foodIdx,
        cl1 = cl1, cl2 = cl2, cl3 = cl3,
        cm1 = cm1, cm2 = cm2,
    }
end

local function CollectBuildPart2()
    local cps = {}
    for i = 1, NUM_CP_SLOTS do
        cps[i] = GetSlotBoundId(i, HOTBAR_CATEGORY_CHAMPION) or 0
    end
    return { cps = cps }
end

local function CollectBuildPart3()
    local skills = {}
    local scribed = {}
    local bars = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
    for barIdx = 1, 2 do
        local hotbarCat = bars[barIdx]
        for sIdx = 1, NUM_BAR_SLOTS do
            local slotNum = BAR_SLOT_INDICES[sIdx]
            local flatIdx = ((barIdx - 1) * NUM_BAR_SLOTS) + sIdx
            local slotType = GetSlotType(slotNum, hotbarCat)
            local boundId = GetSlotBoundId(slotNum, hotbarCat) or 0

            if ACTION_TYPE_CRAFTED_ABILITY and slotType == ACTION_TYPE_CRAFTED_ABILITY and boundId > 0 then
                local realAbilityId = (GetAbilityIdForCraftedAbilityId and GetAbilityIdForCraftedAbilityId(boundId)) or 0
                skills[flatIdx] = realAbilityId
                local s1, s2, s3 = 0, 0, 0
                if SCRIBING_DATA_MANAGER and SCRIBING_DATA_MANAGER.GetCraftedAbilityData then
                    local cData = SCRIBING_DATA_MANAGER:GetCraftedAbilityData(boundId)
                    if cData and cData.GetActiveScriptIds then
                        s1, s2, s3 = cData:GetActiveScriptIds()
                    end
                end
                if #scribed < 12 then
                    scribed[#scribed + 1] = {
                        barSlot = flatIdx,
                        craftedId = boundId,
                        s1 = s1 or 0,
                        s2 = s2 or 0,
                        s3 = s3 or 0,
                    }
                end
            else
                skills[flatIdx] = boundId
            end
        end
    end
    return { skills = skills, scribed = scribed }
end

local function CollectBuildPart4()
    local gear = {}
    for i = 1, NUM_GEAR_SLOTS do
        local equipSlot = EQUIP_SLOTS[i]
        local itemLink = GetItemLink(BAG_WORN, equipSlot)
        if itemLink and itemLink ~= "" then
            local itemId = GetItemId(BAG_WORN, equipSlot) or 0
            local trait = GetItemLinkTraitType(itemLink) or 0
            local quality = GetItemLinkFunctionalQuality(itemLink) or 1
            local enchantId = GetItemLinkFinalEnchantId and GetItemLinkFinalEnchantId(itemLink) or 0
            local enchantCat = (enchantId > 0 and GetEnchantSearchCategoryType) and (GetEnchantSearchCategoryType(enchantId) or 0) or 0
            gear[i] = {
                itemId = itemId,
                trait = trait,
                quality = quality,
                enchant = enchantCat,
            }
        else
            gear[i] = { itemId = 0, trait = 0, quality = 0, enchant = 0 }
        end
    end
    return { gear = gear }
end

-- ============================================================================
-- STOCKAGE & FUSION DES 4 PAQUETS CÔTÉ LEAD
-- ============================================================================

local function GetOrCreateCacheRecord(unitTag)
    local acc = GetUnitDisplayName(unitTag)
    if not acc or acc == "" then acc = CleanText(GetUnitName(unitTag)) end
    local norm = NormalizeAccount(acc)
    if norm == "" then return nil, "" end

    local rec = S.buildCache[norm]
    if not rec then
        rec = {
            account = acc,
            charName = CleanText(GetUnitName(unitTag)),
            partsMask = 0,
            partsCount = 0,
        }
        S.buildCache[norm] = rec
    else
        rec.charName = CleanText(GetUnitName(unitTag))
    end
    return rec, norm
end

local function MarkPartReceived(rec, norm, bitFlag)
    if BitAnd(rec.partsMask or 0, bitFlag) == 0 then
        rec.partsMask = BitOr(rec.partsMask or 0, bitFlag)
        rec.partsCount = (rec.partsCount or 0) + 1
    end
    if rec.partsCount >= 4 and S.pendingNorm == norm then
        S.pendingNorm = nil
    end
    if S.isOpen then
        Inspect.RefreshPanel()
    end
end

-- ============================================================================
-- PROTOCOLES LIBGROUPBROADCAST (247 Requête + 246..243 Réponses)
-- ============================================================================

local function OnInspectRequestReceived(unitTag, data)
    if not data or IsUnitInCombat("player") then return end

    -- Vérifie par @DisplayName normalisé (insensible casse / préfixe @)
    local myNorm = NormalizeAccount(GetUnitDisplayName("player"))
    if myNorm == "" or NormalizeAccount(data.targetAccount) ~= myNorm then return end

    -- Double sécurité côté allié : ne répond qu'aux rangs 1 et 2 d'"Æternal"
    local senderAcc = GetUnitDisplayName(unitTag)
    if not IsAccountAuthorizedLead(senderAcc) then return end

    -- Envoie les 4 petits paquets indépendants dans la file LibGroupBroadcast
    if S.p1Proto then S.p1Proto:Send(CollectBuildPart1()) end
    if S.p2Proto then S.p2Proto:Send(CollectBuildPart2()) end
    if S.p3Proto then S.p3Proto:Send(CollectBuildPart3()) end
    if S.p4Proto then S.p4Proto:Send(CollectBuildPart4()) end
end

local function OnPart1Received(unitTag, data)
    if not S.canInspect or not data then return end
    local rec, norm = GetOrCreateCacheRecord(unitTag)
    if not rec then return end

    rec.raceId   = data.raceId or 0
    rec.classId  = data.classId or 0
    rec.attrMag  = data.attrMag or 0
    rec.attrHp   = data.attrHp or 0
    rec.attrStam = data.attrStam or 0
    rec.mundus1  = MUNDUS_LIST[data.m1Idx or 0] or 0
    rec.mundus2  = MUNDUS_LIST[data.m2Idx or 0] or 0
    rec.foodId   = FOOD_DRINK_LIST[data.foodIdx or 0] or 0
    rec.classLines = { data.cl1 or 0, data.cl2 or 0, data.cl3 or 0 }
    rec.classMasteries = { data.cm1 or 0, data.cm2 or 0 }
    rec.hasP1 = true
    MarkPartReceived(rec, norm, 1)
end

local function OnPart2Received(unitTag, data)
    if not S.canInspect or not data then return end
    local rec, norm = GetOrCreateCacheRecord(unitTag)
    if not rec then return end

    rec.cps = data.cps or {}
    rec.hasP2 = true
    MarkPartReceived(rec, norm, 2)
end

local function OnPart3Received(unitTag, data)
    if not S.canInspect or not data then return end
    local rec, norm = GetOrCreateCacheRecord(unitTag)
    if not rec then return end

    rec.skills = data.skills or {}
    rec.scribed = data.scribed or {}
    rec.hasP3 = true
    MarkPartReceived(rec, norm, 4)
end

local function OnPart4Received(unitTag, data)
    if not S.canInspect or not data then return end
    local rec, norm = GetOrCreateCacheRecord(unitTag)
    if not rec then return end

    rec.gear = data.gear or {}
    rec.hasP4 = true
    MarkPartReceived(rec, norm, 8)
end

local function SetupInspectProtocols()
    local handler = AGT.lgbHandler
    if not handler or not LibGroupBroadcast then return end
    local LGB = LibGroupBroadcast

    local opts = { isRelevantInCombat = false, replaceQueuedMessages = true }

    -- 247 : Requête ciblée par @DisplayName
    local okReq, reqP = pcall(function()
        local p = handler:DeclareProtocol(PROTOCOL_ID_REQ, "AeternalBuildReq")
        p:SetDisplayName("Build Inspect Request (Leads)")
        p:AddField(LGB.CreateStringField("targetAccount", { minLength = 0, maxLength = 40, defaultValue = "" }))
        p:OnData(OnInspectRequestReceived)
        return p:Finalize(opts) and p or nil
    end)
    if okReq and reqP then S.reqProto = reqP end

    -- 246 : P1 — Profil + Mundus + Food + 3 Lignes + 2 Maîtrises (15 octets = 1 trame)
    local ok1, p1 = pcall(function()
        local p = handler:DeclareProtocol(PROTOCOL_ID_P1, "AeternalBuildP1")
        p:SetDisplayName("Build Inspect Overview (Leads)")
        p:AddField(LGB.CreateNumericField("raceId",   { numBits = 5,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("classId",  { numBits = 8,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("attrMag",  { numBits = 7,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("attrHp",   { numBits = 7,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("attrStam", { numBits = 7,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("m1Idx",    { numBits = 4,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("m2Idx",    { numBits = 4,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("foodIdx",  { numBits = 7,  minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("cl1",      { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("cl2",      { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("cl3",      { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("cm1",      { numBits = 20, minValue = 0, trimValues = true, defaultValue = 0 }))
        p:AddField(LGB.CreateNumericField("cm2",      { numBits = 20, minValue = 0, trimValues = true, defaultValue = 0 }))
        p:OnData(OnPart1Received)
        return p:Finalize(opts) and p or nil
    end)
    if ok1 and p1 then S.p1Proto = p1 end

    -- 245 : P2 — 12 Points de Champion (16 octets = 1 trame)
    local ok2, p2 = pcall(function()
        local p = handler:DeclareProtocol(PROTOCOL_ID_P2, "AeternalBuildP2")
        p:SetDisplayName("Build Inspect CP (Leads)")
        p:AddField(LGB.CreateArrayField(
            LGB.CreateNumericField("cps", { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }),
            { minLength = 0, maxLength = NUM_CP_SLOTS }
        ))
        p:OnData(OnPart2Received)
        return p:Finalize(opts) and p or nil
    end)
    if ok2 and p2 then S.p2Proto = p2 end

    -- 244 : P3 — 12 Sorts + Scripts d'Écriture
    local ok3, p3 = pcall(function()
        local p = handler:DeclareProtocol(PROTOCOL_ID_P3, "AeternalBuildP3")
        p:SetDisplayName("Build Inspect Skills (Leads)")
        p:AddField(LGB.CreateArrayField(
            LGB.CreateNumericField("skills", { numBits = 20, minValue = 0, trimValues = true, defaultValue = 0 }),
            { minLength = 0, maxLength = 12 }
        ))
        p:AddField(LGB.CreateArrayField(
            LGB.CreateTableField("scribed", {
                LGB.CreateNumericField("barSlot",   { numBits = 4,  minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("craftedId", { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("s1",        { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("s2",        { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("s3",        { numBits = 10, minValue = 0, trimValues = true, defaultValue = 0 }),
            }),
            { minLength = 0, maxLength = 12 }
        ))
        p:OnData(OnPart3Received)
        return p:Finalize(opts) and p or nil
    end)
    if ok3 and p3 then S.p3Proto = p3 end

    -- 243 : P4 — 14 Pièces d'équipement
    local ok4, p4 = pcall(function()
        local p = handler:DeclareProtocol(PROTOCOL_ID_P4, "AeternalBuildP4")
        p:SetDisplayName("Build Inspect Gear (Leads)")
        p:AddField(LGB.CreateArrayField(
            LGB.CreateTableField("gear", {
                LGB.CreateNumericField("itemId",  { numBits = 20, minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("trait",   { numBits = 6,  minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("quality", { numBits = 3,  minValue = 0, trimValues = true, defaultValue = 0 }),
                LGB.CreateNumericField("enchant", { numBits = 8,  minValue = 0, trimValues = true, defaultValue = 0 }),
            }),
            { minLength = 0, maxLength = NUM_GEAR_SLOTS }
        ))
        p:OnData(OnPart4Received)
        return p:Finalize(opts) and p or nil
    end)
    if ok4 and p4 then S.p4Proto = p4 end
end

-- ============================================================================
-- GESTION DU SÉLECTEUR DE MEMBRES & REQUÊTES D'INSPECTION
-- ============================================================================

local function RebuildRosterList()
    local prevNorm = (S.rosterList[S.selectedIdx] and S.rosterList[S.selectedIdx].norm) or nil
    local count = 0
    local activeNorms = {}

    if IsUnitGrouped("player") then
        for i = 1, 12 do
            local tag = "group" .. i
            if DoesUnitExist(tag) then
                count = count + 1
                local acc = GetUnitDisplayName(tag)
                if not acc or acc == "" then acc = CleanText(GetUnitName(tag)) end
                local norm = NormalizeAccount(acc)
                activeNorms[norm] = true

                local entry = S.rosterList[count]
                if not entry then
                    entry = {}
                    S.rosterList[count] = entry
                end
                entry.tag = tag
                entry.account = acc
                entry.norm = norm
                entry.charName = CleanText(GetUnitName(tag))
                entry.classId = GetUnitClassId(tag) or 0
                entry.isPlayer = AreUnitsEqual(tag, "player")
            end
        end
    else
        count = 1
        local acc = GetUnitDisplayName("player")
        if not acc or acc == "" then acc = CleanText(GetUnitName("player")) end
        local norm = NormalizeAccount(acc)
        activeNorms[norm] = true
        local entry = S.rosterList[1] or {}
        S.rosterList[1] = entry
        entry.tag = "player"
        entry.account = acc
        entry.norm = norm
        entry.charName = CleanText(GetUnitName("player"))
        entry.classId = GetUnitClassId("player") or 0
        entry.isPlayer = true
    end

    for i = count + 1, #S.rosterList do
        S.rosterList[i] = nil
    end
    S.rosterCount = count

    -- Purge le cache des builds des personnes ayant quitté le groupe (zéro fuite mémoire)
    for norm in pairs(S.buildCache) do
        if not activeNorms[norm] then
            S.buildCache[norm] = nil
        end
    end

    local newIdx = 1
    if prevNorm then
        for i = 1, count do
            if S.rosterList[i].norm == prevNorm then
                newIdx = i
                break
            end
        end
    end
    S.selectedIdx = newIdx
end

function Inspect.RequestSelectedBuild()
    if not S.canInspect or IsUnitInCombat("player") then return end
    local entry = S.rosterList[S.selectedIdx]
    if not entry then return end

    S.lastError = nil

    -- Auto-inspection instantanée (zéro réseau)
    if entry.isPlayer then
        S.buildCache[entry.norm] = nil
        OnPart1Received("player", CollectBuildPart1())
        OnPart2Received("player", CollectBuildPart2())
        OnPart3Received("player", CollectBuildPart3())
        OnPart4Received("player", CollectBuildPart4())
        S.pendingNorm = nil
        Inspect.RefreshPanel()
        return
    end

    if not IsUnitGrouped("player") then return end

    -- Diagnostics clairs si un protocole LibGroupBroadcast n'est pas prêt ou désactivé
    if not S.reqProto or not S.p1Proto or not S.p2Proto or not S.p3Proto or not S.p4Proto then
        S.lastError = "|cFF4444ERR: Protocol init failed|r"
        Inspect.RefreshPanel()
        return
    end
    if not S.reqProto:IsEnabled() then
        S.lastError = "|cFF4444ERR: Protocol disabled in LGB|r"
        Inspect.RefreshPanel()
        return
    end

    -- Remet le compteur de réception à 0 pour suivre la progression en direct (0/4 -> 4/4)
    S.buildCache[entry.norm] = nil
    S.pendingNorm = entry.norm
    S.reusableReqPayload.targetAccount = entry.account

    local sent = S.reqProto:Send(S.reusableReqPayload)
    if not sent then
        S.pendingNorm = nil
        S.lastError = "|cFF4444ERR: Request Send() failed|r"
    end
    Inspect.RefreshPanel()
end

-- ============================================================================
-- INTERFACE GAMEPAD (Créée paresseusement à la 1re ouverture chez les Leads)
-- ============================================================================

local function CreateInspectPanel()
    if S.scene then return end

    local wm = WINDOW_MANAGER
    local UI = AGT.Shared.UI
    local prefix = "AeternalGroupTools_InspectPanel"

    local win = wm:CreateTopLevelWindow(prefix)
    win:SetDimensions(1180, 740)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -24)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    win:SetHidden(true)
    S.win = win

    UI.CreateOuterBlackFrame(wm, prefix, win)

    local bg = wm:CreateControl(prefix .. "BG", win, CT_TEXTURE)
    bg:SetAnchorFill()
    bg:SetColor(0.04, 0.04, 0.05, 0.95)
    bg:SetDrawTier(DT_LOW)

    local topAccent = wm:CreateControl(prefix .. "TopAccent", win, CT_TEXTURE)
    topAccent:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    topAccent:SetAnchor(TOPRIGHT, win, TOPRIGHT, 0, 4)
    topAccent:SetColor(1.00, 0.35, 0.00, 1)
    topAccent:SetDrawTier(DT_MEDIUM)

    local titleLabel = wm:CreateControl(prefix .. "Title", win, CT_LABEL)
    titleLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 24, 14)
    titleLabel:SetFont("$(GAMEPAD_BOLD_FONT)|26|outline")
    titleLabel:SetColor(1.00, 0.45, 0.05, 1)
    titleLabel:SetText(S.STR.TITLE)

    local statusLabel = wm:CreateControl(prefix .. "Status", win, CT_LABEL)
    statusLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -24, 18)
    statusLabel:SetFont("$(GAMEPAD_BOLD_FONT)|18|outline")
    statusLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    local selBar = wm:CreateControl(prefix .. "SelBar", win, CT_TEXTURE)
    selBar:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 50)
    selBar:SetAnchor(TOPRIGHT, win, TOPRIGHT, -20, 88)
    selBar:SetColor(0.09, 0.09, 0.12, 0.95)
    selBar:SetDrawTier(DT_MEDIUM)

    local selClassIcon = wm:CreateControl(prefix .. "SelClassIcon", selBar, CT_TEXTURE)
    selClassIcon:SetAnchor(LEFT, selBar, LEFT, 14, 0)
    selClassIcon:SetDimensions(26, 26)
    selClassIcon:SetDrawTier(DT_HIGH)

    local selNameLabel = wm:CreateControl(prefix .. "SelName", selBar, CT_LABEL)
    selNameLabel:SetAnchor(LEFT, selClassIcon, RIGHT, 10, 0)
    selNameLabel:SetDimensions(760, 34)
    selNameLabel:SetFont("$(GAMEPAD_BOLD_FONT)|21|outline")
    selNameLabel:SetColor(1, 1, 1, 1)
    selNameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local selCountLabel = wm:CreateControl(prefix .. "SelCount", selBar, CT_LABEL)
    selCountLabel:SetAnchor(RIGHT, selBar, RIGHT, -14, 0)
    selCountLabel:SetFont("$(GAMEPAD_BOLD_FONT)|18|outline")
    selCountLabel:SetColor(0.85, 0.85, 0.90, 1)
    selCountLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    local tabW = 374
    local tabs = {}
    local tabTitles = { S.STR.TAB_OVERVIEW, S.STR.TAB_GEAR, S.STR.TAB_SKILLS }
    for i = 1, 3 do
        local tBG = wm:CreateControl(prefix .. "TabBG" .. i, win, CT_TEXTURE)
        tBG:SetAnchor(TOPLEFT, win, TOPLEFT, 20 + ((i - 1) * (tabW + 9)), 96)
        tBG:SetDimensions(tabW, 34)
        tBG:SetDrawTier(DT_MEDIUM)

        local tLbl = wm:CreateControl(prefix .. "TabLbl" .. i, tBG, CT_LABEL)
        tLbl:SetAnchorFill()
        tLbl:SetFont("$(GAMEPAD_BOLD_FONT)|19|outline")
        tLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        tLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        tLbl:SetText(tabTitles[i])
        tabs[i] = { bg = tBG, lbl = tLbl }
    end

    local contentArea = wm:CreateControl(prefix .. "Content", win, CT_CONTROL)
    contentArea:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 140)
    contentArea:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -44)

    local promptLabel = wm:CreateControl(prefix .. "Prompt", contentArea, CT_LABEL)
    promptLabel:SetAnchor(CENTER, contentArea, CENTER, 0, 0)
    promptLabel:SetFont("$(GAMEPAD_MEDIUM_FONT)|22|outline")
    promptLabel:SetColor(0.75, 0.75, 0.80, 1)
    promptLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    -- ONGLET 1 : OVERVIEW & CHAMPION POINTS
    local pageOverview = wm:CreateControl(prefix .. "PageOverview", contentArea, CT_CONTROL)
    pageOverview:SetAnchorFill()
    pageOverview:SetHidden(true)

    local function MakeSectionBox(parent, name, x, y, w, h, titleText)
        local box = wm:CreateControl(prefix .. name, parent, CT_TEXTURE)
        box:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
        box:SetDimensions(w, h)
        box:SetColor(0.07, 0.07, 0.09, 0.90)
        box:SetDrawTier(DT_LOW)

        local accent = wm:CreateControl(prefix .. name .. "Acc", box, CT_TEXTURE)
        accent:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
        accent:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
        accent:SetWidth(3)
        accent:SetColor(1.00, 0.45, 0.05, 0.9)

        local hdr = wm:CreateControl(prefix .. name .. "Hdr", box, CT_LABEL)
        hdr:SetAnchor(TOPLEFT, box, TOPLEFT, 14, 8)
        hdr:SetFont("$(GAMEPAD_BOLD_FONT)|16|outline")
        hdr:SetColor(0.95, 0.78, 0.22, 1)
        hdr:SetText(titleText)
        return box
    end

    local boxProfile = MakeSectionBox(pageOverview, "BoxProf", 0, 0, 555, 104, S.STR.SEC_PROFILE)
    local ovClassIcon = wm:CreateControl(prefix .. "OvClsIco", boxProfile, CT_TEXTURE)
    ovClassIcon:SetAnchor(TOPLEFT, boxProfile, TOPLEFT, 16, 34)
    ovClassIcon:SetDimensions(52, 52)

    local ovIdentity = wm:CreateControl(prefix .. "OvIdent", boxProfile, CT_LABEL)
    ovIdentity:SetAnchor(TOPLEFT, ovClassIcon, TOPRIGHT, 14, 2)
    ovIdentity:SetDimensions(455, 26)
    ovIdentity:SetFont("$(GAMEPAD_BOLD_FONT)|20|outline")
    ovIdentity:SetColor(1, 1, 1, 1)

    local ovRaceClass = wm:CreateControl(prefix .. "OvRaceCls", boxProfile, CT_LABEL)
    ovRaceClass:SetAnchor(TOPLEFT, ovIdentity, BOTTOMLEFT, 0, 3)
    ovRaceClass:SetDimensions(455, 24)
    ovRaceClass:SetFont("$(GAMEPAD_MEDIUM_FONT)|18|outline")
    ovRaceClass:SetColor(0.80, 0.85, 0.92, 1)

    local boxLines = MakeSectionBox(pageOverview, "BoxLines", 0, 112, 555, 158, S.STR.SEC_CLASS_LINES)
    local ovClassLineLabels = {}
    for i = 1, MAX_OVERVIEW_LINES do
        local lbl = wm:CreateControl(prefix .. "OvLine" .. i, boxLines, CT_LABEL)
        lbl:SetAnchor(TOPLEFT, boxLines, TOPLEFT, 18, 30 + ((i - 1) * 24))
        lbl:SetDimensions(520, 22)
        lbl:SetFont("$(GAMEPAD_MEDIUM_FONT)|17|outline")
        lbl:SetColor(0.92, 0.92, 0.95, 1)
        ovClassLineLabels[i] = lbl
    end

    local boxAttrs = MakeSectionBox(pageOverview, "BoxAttrs", 0, 278, 555, 72, S.STR.SEC_ATTRS)
    local ovAttrs = wm:CreateControl(prefix .. "OvAttrs", boxAttrs, CT_LABEL)
    ovAttrs:SetAnchor(TOPLEFT, boxAttrs, TOPLEFT, 18, 34)
    ovAttrs:SetDimensions(520, 28)
    ovAttrs:SetFont("$(GAMEPAD_BOLD_FONT)|19|outline")

    local boxMundus = MakeSectionBox(pageOverview, "BoxMundus", 0, 358, 555, 92, S.STR.SEC_MUNDUS)
    local ovMundusIcon = wm:CreateControl(prefix .. "OvMunIco", boxMundus, CT_TEXTURE)
    ovMundusIcon:SetAnchor(TOPLEFT, boxMundus, TOPLEFT, 16, 36)
    ovMundusIcon:SetDimensions(38, 38)
    local ovMundusLbl = wm:CreateControl(prefix .. "OvMunLbl", boxMundus, CT_LABEL)
    ovMundusLbl:SetAnchor(LEFT, ovMundusIcon, RIGHT, 12, 0)
    ovMundusLbl:SetDimensions(470, 44)
    ovMundusLbl:SetFont("$(GAMEPAD_BOLD_FONT)|18|outline")
    ovMundusLbl:SetColor(0.95, 0.95, 1, 1)
    ovMundusLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local boxFood = MakeSectionBox(pageOverview, "BoxFood", 0, 458, 555, 92, S.STR.SEC_FOOD)
    local ovFoodIcon = wm:CreateControl(prefix .. "OvFoodIco", boxFood, CT_TEXTURE)
    ovFoodIcon:SetAnchor(TOPLEFT, boxFood, TOPLEFT, 16, 36)
    ovFoodIcon:SetDimensions(38, 38)
    local ovFoodLbl = wm:CreateControl(prefix .. "OvFoodLbl", boxFood, CT_LABEL)
    ovFoodLbl:SetAnchor(LEFT, ovFoodIcon, RIGHT, 12, 0)
    ovFoodLbl:SetDimensions(470, 44)
    ovFoodLbl:SetFont("$(GAMEPAD_BOLD_FONT)|18|outline")
    ovFoodLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local boxCP = MakeSectionBox(pageOverview, "BoxCP", 570, 0, 570, 550, S.STR.SEC_CP)
    local cpGroupHeaders = {}
    local cpSlotLabels = {}
    local cpColors = {
        [1] = { 0.30, 0.90, 0.35 },
        [2] = { 0.30, 0.68, 1.00 },
        [3] = { 1.00, 0.35, 0.35 },
    }
    for g = 1, 3 do
        local baseY = 36 + ((g - 1) * 168)
        local gHdr = wm:CreateControl(prefix .. "CPHdr" .. g, boxCP, CT_LABEL)
        gHdr:SetAnchor(TOPLEFT, boxCP, TOPLEFT, 18, baseY)
        gHdr:SetFont("$(GAMEPAD_BOLD_FONT)|18|outline")
        gHdr:SetColor(cpColors[g][1], cpColors[g][2], cpColors[g][3], 1)
        cpGroupHeaders[g] = gHdr

        for j = 1, 4 do
            local cpIdx = ((g - 1) * 4) + j
            local lbl = wm:CreateControl(prefix .. "CP" .. cpIdx, boxCP, CT_LABEL)
            lbl:SetAnchor(TOPLEFT, boxCP, TOPLEFT, 28, baseY + 26 + ((j - 1) * 30))
            lbl:SetDimensions(520, 26)
            lbl:SetFont("$(GAMEPAD_MEDIUM_FONT)|18|outline")
            lbl:SetColor(0.92, 0.92, 0.95, 1)
            cpSlotLabels[cpIdx] = lbl
        end
    end

    -- ONGLET 2 : ÉQUIPEMENT (14 PIÈCES)
    local pageGear = wm:CreateControl(prefix .. "PageGear", contentArea, CT_CONTROL)
    pageGear:SetAnchorFill()
    pageGear:SetHidden(true)

    local gHdrBG = wm:CreateControl(prefix .. "GearHdrBG", pageGear, CT_TEXTURE)
    gHdrBG:SetAnchor(TOPLEFT, pageGear, TOPLEFT, 0, 0)
    gHdrBG:SetAnchor(TOPRIGHT, pageGear, TOPRIGHT, 0, 30)
    gHdrBG:SetColor(0.10, 0.10, 0.13, 0.95)

    local function MakeGearHdr(suffix, x, w, text)
        local lbl = wm:CreateControl(prefix .. "GH_" .. suffix, gHdrBG, CT_LABEL)
        lbl:SetAnchor(LEFT, gHdrBG, LEFT, x, 0)
        lbl:SetDimensions(w, 28)
        lbl:SetFont("$(GAMEPAD_BOLD_FONT)|16|outline")
        lbl:SetColor(0.95, 0.80, 0.25, 1)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetText(text)
    end
    MakeGearHdr("Slot", 10, 110, S.STR.COL_SLOT)
    MakeGearHdr("Item", 125, 440, S.STR.COL_ITEM)
    MakeGearHdr("Weight", 575, 165, S.STR.COL_WEIGHT)
    MakeGearHdr("Trait", 748, 175, S.STR.COL_TRAIT)
    MakeGearHdr("Enchant", 930, 200, S.STR.COL_ENCHANT)

    local gearRows = {}
    local gearRowH = 36
    for i = 1, NUM_GEAR_SLOTS do
        local rP = prefix .. "GearRow" .. i
        local r = wm:CreateControl(rP, pageGear, CT_CONTROL)
        r:SetAnchor(TOPLEFT, pageGear, TOPLEFT, 0, 34 + ((i - 1) * gearRowH))
        r:SetDimensions(1140, gearRowH)

        local rBG = wm:CreateControl(rP .. "BG", r, CT_TEXTURE)
        rBG:SetAnchorFill()
        rBG:SetColor((i % 2 == 1) and 0.08 or 0.055, (i % 2 == 1) and 0.08 or 0.055, (i % 2 == 1) and 0.10 or 0.075, 0.88)
        rBG:SetDrawTier(DT_LOW)

        local slotLbl = wm:CreateControl(rP .. "Slot", r, CT_LABEL)
        slotLbl:SetAnchor(LEFT, r, LEFT, 10, 0)
        slotLbl:SetDimensions(105, gearRowH)
        slotLbl:SetFont("$(GAMEPAD_MEDIUM_FONT)|16|outline")
        slotLbl:SetColor(0.75, 0.78, 0.85, 1)
        slotLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        slotLbl:SetText(S.SLOT_LABELS[i])

        local icon = wm:CreateControl(rP .. "Ico", r, CT_TEXTURE)
        icon:SetAnchor(LEFT, r, LEFT, 122, 0)
        icon:SetDimensions(28, 28)
        icon:SetDrawTier(DT_HIGH)

        local function MakeGearCell(suf, x, w, font)
            local lbl = wm:CreateControl(rP .. suf, r, CT_LABEL)
            lbl:SetAnchor(LEFT, r, LEFT, x, 0)
            lbl:SetDimensions(w, gearRowH)
            lbl:SetFont(font)
            lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            lbl:SetMaxLineCount(1)
            return lbl
        end

        gearRows[i] = {
            icon = icon,
            itemLbl = MakeGearCell("Item", 156, 412, "$(GAMEPAD_BOLD_FONT)|16|outline"),
            weightLbl = MakeGearCell("Wgt", 575, 165, "$(GAMEPAD_MEDIUM_FONT)|16|outline"),
            traitLbl = MakeGearCell("Trt", 748, 175, "$(GAMEPAD_MEDIUM_FONT)|16|outline"),
            enchantLbl = MakeGearCell("Enc", 930, 200, "$(GAMEPAD_MEDIUM_FONT)|15|outline"),
        }
        gearRows[i].weightLbl:SetColor(0.85, 0.85, 0.90, 1)
        gearRows[i].traitLbl:SetColor(0.70, 0.90, 1.00, 1)
        gearRows[i].enchantLbl:SetColor(0.85, 0.72, 1.00, 1)
    end

    -- ONGLET 3 : COMPÉTENCES (BARRE 1 & 2) + DÉTAIL ÉCRITURE EN DESSOUS
    local pageSkills = wm:CreateControl(prefix .. "PageSkills", contentArea, CT_CONTROL)
    pageSkills:SetAnchorFill()
    pageSkills:SetHidden(true)

    local barBoxes = {}
    local barNames = { S.STR.FRONT_BAR, S.STR.BACK_BAR }
    for b = 1, 2 do
        local boxY = (b - 1) * 144
        local bBox = MakeSectionBox(pageSkills, "SkillBar" .. b, 0, boxY, 1140, 134, barNames[b])
        barBoxes[b] = {}

        for s = 1, NUM_BAR_SLOTS do
            local slotX = 24 + ((s - 1) * 184) + (s == 6 and 12 or 0)
            local holder = wm:CreateControl(prefix .. "Sk_" .. b .. "_" .. s, bBox, CT_CONTROL)
            holder:SetAnchor(TOPLEFT, bBox, TOPLEFT, slotX, 34)
            holder:SetDimensions(172, 94)

            local iconBorder = wm:CreateControl(prefix .. "SkBdr_" .. b .. "_" .. s, holder, CT_TEXTURE)
            iconBorder:SetAnchor(TOP, holder, TOP, 0, 0)
            iconBorder:SetDimensions(56, 56)
            if s == 6 then
                iconBorder:SetColor(1.00, 0.78, 0.15, 1)
            else
                iconBorder:SetColor(0.28, 0.28, 0.34, 1)
            end

            local ico = wm:CreateControl(prefix .. "SkIco_" .. b .. "_" .. s, iconBorder, CT_TEXTURE)
            ico:SetAnchor(TOPLEFT, iconBorder, TOPLEFT, 2, 2)
            ico:SetAnchor(BOTTOMRIGHT, iconBorder, BOTTOMRIGHT, -2, -2)
            ico:SetDrawTier(DT_HIGH)

            local nameLbl = wm:CreateControl(prefix .. "SkLbl_" .. b .. "_" .. s, holder, CT_LABEL)
            nameLbl:SetAnchor(TOP, iconBorder, BOTTOM, 0, 4)
            nameLbl:SetDimensions(172, 34)
            nameLbl:SetFont("$(GAMEPAD_MEDIUM_FONT)|14|outline")
            nameLbl:SetColor(0.95, 0.95, 0.98, 1)
            nameLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            nameLbl:SetVerticalAlignment(TEXT_ALIGN_TOP)
            nameLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            nameLbl:SetMaxLineCount(2)

            barBoxes[b][s] = { icon = ico, label = nameLbl }
        end
    end

    local scribedBox = MakeSectionBox(pageSkills, "ScribedBox", 0, 296, 1140, 256, S.STR.SCRIBED_HDR)
    local noScribedLbl = wm:CreateControl(prefix .. "NoScribed", scribedBox, CT_LABEL)
    noScribedLbl:SetAnchor(CENTER, scribedBox, CENTER, 0, 10)
    noScribedLbl:SetFont("$(GAMEPAD_MEDIUM_FONT)|18|outline")
    noScribedLbl:SetColor(0.65, 0.65, 0.70, 1)
    noScribedLbl:SetText(S.STR.NO_SCRIBED)

    local scribedRows = {}
    for i = 1, MAX_SCRIBED_ROWS do
        local sP = prefix .. "ScrRow" .. i
        local row = wm:CreateControl(sP, scribedBox, CT_CONTROL)
        row:SetAnchor(TOPLEFT, scribedBox, TOPLEFT, 14, 34 + ((i - 1) * 35))
        row:SetDimensions(1112, 33)
        row:SetHidden(true)

        local rBG = wm:CreateControl(sP .. "BG", row, CT_TEXTURE)
        rBG:SetAnchorFill()
        rBG:SetColor((i % 2 == 1) and 0.10 or 0.07, (i % 2 == 1) and 0.10 or 0.07, (i % 2 == 1) and 0.14 or 0.10, 0.85)
        rBG:SetDrawTier(DT_LOW)

        local barTag = wm:CreateControl(sP .. "Tag", row, CT_LABEL)
        barTag:SetAnchor(LEFT, row, LEFT, 10, 0)
        barTag:SetDimensions(52, 32)
        barTag:SetFont("$(GAMEPAD_BOLD_FONT)|15|outline")
        barTag:SetColor(1.00, 0.65, 0.15, 1)
        barTag:SetVerticalAlignment(TEXT_ALIGN_CENTER)

        local icon = wm:CreateControl(sP .. "Ico", row, CT_TEXTURE)
        icon:SetAnchor(LEFT, barTag, RIGHT, 6, 0)
        icon:SetDimensions(28, 28)
        icon:SetDrawTier(DT_HIGH)

        local grimoireLbl = wm:CreateControl(sP .. "Grim", row, CT_LABEL)
        grimoireLbl:SetAnchor(LEFT, icon, RIGHT, 10, 0)
        grimoireLbl:SetDimensions(240, 32)
        grimoireLbl:SetFont("$(GAMEPAD_BOLD_FONT)|16|outline")
        grimoireLbl:SetColor(1, 1, 1, 1)
        grimoireLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        grimoireLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        grimoireLbl:SetMaxLineCount(1)

        local scriptsLbl = wm:CreateControl(sP .. "Scr", row, CT_LABEL)
        scriptsLbl:SetAnchor(LEFT, grimoireLbl, RIGHT, 12, 0)
        scriptsLbl:SetAnchor(RIGHT, row, RIGHT, -10, 0)
        scriptsLbl:SetHeight(32)
        scriptsLbl:SetFont("$(GAMEPAD_MEDIUM_FONT)|16|outline")
        scriptsLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        scriptsLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        scriptsLbl:SetMaxLineCount(1)

        scribedRows[i] = {
            ctrl = row,
            barTag = barTag,
            icon = icon,
            grimoireLbl = grimoireLbl,
            scriptsLbl = scriptsLbl,
        }
    end

    local footerLabel = wm:CreateControl(prefix .. "Footer", win, CT_LABEL)
    footerLabel:SetAnchor(BOTTOM, win, BOTTOM, 0, -14)
    footerLabel:SetFont("$(GAMEPAD_MEDIUM_FONT)|17|outline")
    footerLabel:SetColor(0.80, 0.80, 0.85, 1)
    footerLabel:SetText(S.STR.FOOTER_HINT)

    S.ui = {
        statusLabel = statusLabel,
        selClassIcon = selClassIcon,
        selNameLabel = selNameLabel,
        selCountLabel = selCountLabel,
        tabs = tabs,
        promptLabel = promptLabel,
        pageOverview = pageOverview,
        ovClassIcon = ovClassIcon,
        ovIdentity = ovIdentity,
        ovRaceClass = ovRaceClass,
        ovClassLineLabels = ovClassLineLabels,
        ovAttrs = ovAttrs,
        ovMundusIcon = ovMundusIcon,
        ovMundusLbl = ovMundusLbl,
        ovFoodIcon = ovFoodIcon,
        ovFoodLbl = ovFoodLbl,
        cpGroupHeaders = cpGroupHeaders,
        cpSlotLabels = cpSlotLabels,
        pageGear = pageGear,
        gearRows = gearRows,
        pageSkills = pageSkills,
        barBoxes = barBoxes,
        noScribedLbl = noScribedLbl,
        scribedRows = scribedRows,
    }

    local scene = ZO_Scene:New(INSPECT_SCENE_NAME, SCENE_MANAGER)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    end
    if MINIMIZE_CHAT_FRAGMENT then
        scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    end
    if GAMEPAD_MENU_SOUND_FRAGMENT then
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    end
    scene:AddFragment(ZO_FadeSceneFragment:New(win))
    S.scene = scene

    S.keybindGroup = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = S.STR.KEY_REQUEST,
            keybind = "UI_SHORTCUT_PRIMARY",
            enabled = function()
                return not IsUnitInCombat("player")
            end,
            callback = function()
                PlaySound(SOUNDS.DEFAULT_CLICK)
                Inspect.RequestSelectedBuild()
            end,
        },
        {
            name = S.STR.KEY_PREV_TAB,
            keybind = "UI_SHORTCUT_LEFT_SHOULDER",
            callback = function()
                S.activeTab = (S.activeTab <= 1) and 3 or (S.activeTab - 1)
                PlaySound(SOUNDS.GAMEPAD_PAGE_BACK)
                Inspect.RefreshPanel()
            end,
        },
        {
            name = S.STR.KEY_NEXT_TAB,
            keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
            callback = function()
                S.activeTab = (S.activeTab >= 3) and 1 or (S.activeTab + 1)
                PlaySound(SOUNDS.GAMEPAD_PAGE_FORWARD)
                Inspect.RefreshPanel()
            end,
        },
    }
    if ZO_Gamepad_AddBackNavigationKeybindDescriptors then
        ZO_Gamepad_AddBackNavigationKeybindDescriptors(S.keybindGroup, GAME_NAVIGATION_TYPE_BUTTON, function()
            PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
            Inspect.ClosePanel()
        end)
    else
        S.keybindGroup[#S.keybindGroup + 1] = KEYBIND_STRIP:GenerateGamepadBackButtonDescriptor(function()
            Inspect.ClosePanel()
        end)
    end

    S.inputHandler = {
        UpdateDirectionalInput = function()
            if not S.isOpen or S.rosterCount <= 1 then return end
            local xLeft = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
            if xLeft and (xLeft > 0.45 or xLeft < -0.45) then
                local nowMs = GetFrameTimeMilliseconds()
                if (nowMs - S.lastStickMs) >= STICK_REPEAT_MS then
                    S.lastStickMs = nowMs
                    if xLeft > 0.45 then
                        S.selectedIdx = (S.selectedIdx >= S.rosterCount) and 1 or (S.selectedIdx + 1)
                    else
                        S.selectedIdx = (S.selectedIdx <= 1) and S.rosterCount or (S.selectedIdx - 1)
                    end
                    S.lastError = nil
                    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
                    Inspect.RefreshPanel()
                end
            end
        end,
    }

    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWN then
            S.isOpen = true
            S.lastError = nil
            RebuildRosterList()
            Inspect.RefreshPanel()
            KEYBIND_STRIP:AddKeybindButtonGroup(S.keybindGroup)
            DIRECTIONAL_INPUT:Activate(S.inputHandler, win)
        elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
            if S.isOpen then
                S.isOpen = false
                DIRECTIONAL_INPUT:Deactivate(S.inputHandler)
                KEYBIND_STRIP:RemoveKeybindButtonGroup(S.keybindGroup)
            end
        end
    end)
end

-- ============================================================================
-- RENDU DES 3 ONGLETS DE L'INSPECTEUR
-- ============================================================================

local function RenderOverviewTab(ui, entry, data)
    local CFG = AGT.Shared.CFG

    local clsTex = CFG.CLASS_ICONS[data.classId] or CFG.TEX_BLANK
    ui.ovClassIcon:SetTexture(clsTex)
    ui.ovIdentity:SetText(string_format("%s  |cAAAAAA(%s)|r", entry.account, data.charName or entry.charName or ""))

    local raceName = (data.raceId and data.raceId > 0) and CleanText(GetRaceName(GENDER_MALE or 1, data.raceId)) or "?"
    local className = (data.classId and data.classId > 0) and CleanText(GetClassName(GENDER_MALE or 1, data.classId)) or "?"
    ui.ovRaceClass:SetText(string_format("%s  •  %s", raceName, className))

    -- Lignes de classe actives (jusqu'à 3) + Passifs de Maîtrise de classe achetés (en doré)
    local lines = data.classLines or {}
    local masteries = data.classMasteries or {}
    local rowIdx = 0

    for i = 1, #lines do
        local lineId = lines[i]
        if lineId and lineId > 0 and rowIdx < MAX_OVERVIEW_LINES then
            rowIdx = rowIdx + 1
            local lineName = GetSkillLineNameById and CleanText(GetSkillLineNameById(lineId)) or tostring(lineId)
            ui.ovClassLineLabels[rowIdx]:SetText("|cFF8822•|r  " .. lineName)
            ui.ovClassLineLabels[rowIdx]:SetColor(0.92, 0.92, 0.95, 1)
            ui.ovClassLineLabels[rowIdx]:SetHidden(false)
        end
    end

    for i = 1, #masteries do
        local abId = masteries[i]
        if abId and abId > 0 and rowIdx < MAX_OVERVIEW_LINES then
            rowIdx = rowIdx + 1
            local mName = CleanText(GetAbilityName(abId))
            ui.ovClassLineLabels[rowIdx]:SetText("|cFFD233★|r  " .. mName)
            ui.ovClassLineLabels[rowIdx]:SetColor(1.00, 0.88, 0.35, 1)
            ui.ovClassLineLabels[rowIdx]:SetHidden(false)
        end
    end

    for i = rowIdx + 1, MAX_OVERVIEW_LINES do
        ui.ovClassLineLabels[i]:SetHidden(true)
    end

    ui.ovAttrs:SetText(string_format(S.STR.ATTR_FORMAT, data.attrMag or 0, data.attrHp or 0, data.attrStam or 0))

    -- Mundus (1 ou 2)
    local m1, m2 = data.mundus1 or 0, data.mundus2 or 0
    if m1 > 0 then
        ui.ovMundusIcon:SetTexture(GetAbilityIcon(m1) or CFG.TEX_BLANK)
        ui.ovMundusIcon:SetHidden(false)
        local mName = CleanText(GetAbilityName(m1))
        if m2 > 0 then
            mName = mName .. "\n" .. CleanText(GetAbilityName(m2))
        end
        ui.ovMundusLbl:SetText(mName)
        ui.ovMundusLbl:SetColor(0.95, 0.95, 1, 1)
    else
        ui.ovMundusIcon:SetHidden(true)
        ui.ovMundusLbl:SetText(S.STR.NONE)
        ui.ovMundusLbl:SetColor(1.00, 0.35, 0.35, 1)
    end

    -- Nourriture / Boisson
    local foodId = data.foodId or 0
    if foodId > 0 then
        ui.ovFoodIcon:SetTexture(GetAbilityIcon(foodId) or CFG.TEX_BLANK)
        ui.ovFoodIcon:SetHidden(false)
        ui.ovFoodLbl:SetText(CleanText(GetAbilityName(foodId)))
        ui.ovFoodLbl:SetColor(0.35, 1.00, 0.45, 1)
    else
        ui.ovFoodIcon:SetHidden(true)
        ui.ovFoodLbl:SetText(S.STR.NONE)
        ui.ovFoodLbl:SetColor(1.00, 0.35, 0.35, 1)
    end

    -- 12 Points de Champion slottés
    local cps = data.cps or {}
    for g = 1, 3 do
        local firstSlot = ((g - 1) * 4) + 1
        local discId = GetRequiredChampionDisciplineIdForSlot and GetRequiredChampionDisciplineIdForSlot(firstSlot, HOTBAR_CATEGORY_CHAMPION) or 0
        local discName = (discId and discId > 0 and GetChampionDisciplineName) and CleanText(GetChampionDisciplineName(discId)) or ("Discipline " .. g)
        ui.cpGroupHeaders[g]:SetText(discName)

        for j = 1, 4 do
            local idx = ((g - 1) * 4) + j
            local cpId = cps[idx] or 0
            if not data.hasP2 then
                ui.cpSlotLabels[idx]:SetText("•  ...")
                ui.cpSlotLabels[idx]:SetColor(0.55, 0.55, 0.60, 1)
            elseif cpId > 0 then
                ui.cpSlotLabels[idx]:SetText("•  " .. CleanText(GetChampionSkillName(cpId)))
                ui.cpSlotLabels[idx]:SetColor(0.94, 0.94, 0.97, 1)
            else
                ui.cpSlotLabels[idx]:SetText("•  " .. S.STR.EMPTY_SLOT)
                ui.cpSlotLabels[idx]:SetColor(0.45, 0.45, 0.50, 1)
            end
        end
    end
end

local function RenderGearTab(ui, data)
    local CFG = AGT.Shared.CFG
    local gear = data.gear or {}

    for i = 1, NUM_GEAR_SLOTS do
        local row = ui.gearRows[i]
        local g = gear[i]
        local itemId = g and g.itemId or 0

        if itemId > 0 then
            local miniLink = string_format("|H1:item:%d:364:50:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
            local icon = GetItemLinkIcon(miniLink)
            local hasSet, setName = GetItemLinkSetInfo(miniLink, false)
            local itemName = CleanText(GetItemLinkName(miniLink))
            local displayName = (hasSet and setName and setName ~= "") and CleanText(setName) or itemName

            local qCol = QUALITY_COLORS[g.quality or 1] or QUALITY_COLORS[1]
            row.icon:SetTexture((icon and icon ~= "") and icon or CFG.TEX_BLANK)
            row.icon:SetHidden(false)
            row.itemLbl:SetText(displayName)
            row.itemLbl:SetColor(qCol[1], qCol[2], qCol[3], 1)

            local armorType = GetItemLinkArmorType(miniLink)
            local weightText = "—"
            if armorType and armorType ~= ARMORTYPE_NONE then
                weightText = CleanText(GetString("SI_ARMORTYPE", armorType))
            elseif i >= 11 then
                local wType = GetItemLinkWeaponType(miniLink)
                if wType and wType ~= WEAPONTYPE_NONE then
                    weightText = CleanText(GetString("SI_WEAPONTYPE", wType))
                end
            end
            row.weightLbl:SetText(weightText)

            local traitText = (g.trait and g.trait > 0) and CleanText(GetString("SI_ITEMTRAITTYPE", g.trait)) or "—"
            row.traitLbl:SetText(traitText)

            local enchText = (g.enchant and g.enchant > 0) and CleanText(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", g.enchant)) or "—"
            row.enchantLbl:SetText(enchText)
        else
            row.icon:SetHidden(true)
            row.itemLbl:SetText(S.STR.EMPTY_SLOT)
            row.itemLbl:SetColor(0.45, 0.45, 0.50, 1)
            row.weightLbl:SetText("—")
            row.traitLbl:SetText("—")
            row.enchantLbl:SetText("—")
        end
    end
end

local function RenderSkillsTab(ui, data)
    local CFG = AGT.Shared.CFG
    local skills = data.skills or {}
    local scribed = data.scribed or {}

    for b = 1, 2 do
        for s = 1, NUM_BAR_SLOTS do
            local flatIdx = ((b - 1) * NUM_BAR_SLOTS) + s
            local abId = skills[flatIdx] or 0
            local cell = ui.barBoxes[b][s]
            if abId > 0 then
                cell.icon:SetTexture(GetAbilityIcon(abId) or CFG.TEX_BLANK)
                cell.icon:SetHidden(false)
                cell.label:SetText(CleanText(GetAbilityName(abId)))
                cell.label:SetColor(0.95, 0.95, 0.98, 1)
            else
                cell.icon:SetHidden(true)
                cell.label:SetText(S.STR.EMPTY_SLOT)
                cell.label:SetColor(0.45, 0.45, 0.50, 1)
            end
        end
    end

    local scCount = #scribed
    ui.noScribedLbl:SetHidden(scCount > 0)

    for i = 1, MAX_SCRIBED_ROWS do
        local row = ui.scribedRows[i]
        local sc = scribed[i]
        if sc and (sc.craftedId or 0) > 0 then
            local barLabel = (sc.barSlot and sc.barSlot > NUM_BAR_SLOTS) and "Back" or "Front"
            row.barTag:SetText(barLabel)

            local abId = (GetAbilityIdForCraftedAbilityId and GetAbilityIdForCraftedAbilityId(sc.craftedId)) or (skills[sc.barSlot] or 0)
            row.icon:SetTexture((abId > 0 and GetAbilityIcon(abId)) or CFG.TEX_BLANK)

            local grimName = (GetCraftedAbilityDisplayName and CleanText(GetCraftedAbilityDisplayName(sc.craftedId)))
                or (abId > 0 and CleanText(GetAbilityName(abId))) or "?"
            row.grimoireLbl:SetText(grimName)

            local n1 = (sc.s1 and sc.s1 > 0 and GetCraftedAbilityScriptDisplayName) and CleanText(GetCraftedAbilityScriptDisplayName(sc.s1)) or "—"
            local n2 = (sc.s2 and sc.s2 > 0 and GetCraftedAbilityScriptDisplayName) and CleanText(GetCraftedAbilityScriptDisplayName(sc.s2)) or "—"
            local n3 = (sc.s3 and sc.s3 > 0 and GetCraftedAbilityScriptDisplayName) and CleanText(GetCraftedAbilityScriptDisplayName(sc.s3)) or "—"

            row.scriptsLbl:SetText(string_format("|c44DDEE%s|r   |c666666•|r   |cFFD044%s|r   |c666666•|r   |cCC77FF%s|r", n1, n2, n3))
            row.ctrl:SetHidden(false)
        else
            row.ctrl:SetHidden(true)
        end
    end
end

function Inspect.RefreshPanel()
    local ui = S.ui
    if not ui then return end

    local CFG = AGT.Shared.CFG
    local entry = S.rosterList[S.selectedIdx]

    if entry then
        local cTex = CFG.CLASS_ICONS[entry.classId]
        if cTex and cTex ~= CFG.TEX_BLANK then
            ui.selClassIcon:SetTexture(cTex)
            ui.selClassIcon:SetHidden(false)
        else
            ui.selClassIcon:SetHidden(true)
        end
        ui.selNameLabel:SetText(string_format("<  %s  |cAAAAAA(%s)|r  >", entry.account, entry.charName or ""))
        ui.selCountLabel:SetText(string_format("%d / %d", S.selectedIdx, S.rosterCount))
    else
        ui.selClassIcon:SetHidden(true)
        ui.selNameLabel:SetText("—")
        ui.selCountLabel:SetText("0 / 0")
    end

    for i = 1, 3 do
        if i == S.activeTab then
            ui.tabs[i].bg:SetColor(1.00, 0.35, 0.00, 0.92)
            ui.tabs[i].lbl:SetColor(1, 1, 1, 1)
        else
            ui.tabs[i].bg:SetColor(0.12, 0.12, 0.15, 0.90)
            ui.tabs[i].lbl:SetColor(0.70, 0.70, 0.75, 1)
        end
    end

    local data = entry and S.buildCache[entry.norm] or nil
    local partsCount = data and (data.partsCount or 0) or 0
    local isPending = entry and (S.pendingNorm == entry.norm)

    if S.lastError then
        ui.statusLabel:SetText(S.lastError)
    elseif IsUnitInCombat("player") then
        ui.statusLabel:SetText(S.STR.STATUS_COMBAT)
    elseif isPending and partsCount < 4 then
        ui.statusLabel:SetText(string_format(S.STR.STATUS_SENT, partsCount))
    elseif partsCount >= 4 then
        ui.statusLabel:SetText(S.STR.STATUS_LOADED)
    elseif partsCount > 0 then
        ui.statusLabel:SetText(string_format(S.STR.STATUS_SENT, partsCount))
    else
        ui.statusLabel:SetText(S.STR.STATUS_READY)
    end

    -- Vérifie si l'onglet actif possède déjà ses données (affichage progressif paquet par paquet)
    local tabHasData = false
    if data then
        if S.activeTab == 1 then
            tabHasData = (data.hasP1 == true)
        elseif S.activeTab == 2 then
            tabHasData = (data.hasP4 == true)
        else
            tabHasData = (data.hasP3 == true)
        end
    end

    if not tabHasData then
        ui.pageOverview:SetHidden(true)
        ui.pageGear:SetHidden(true)
        ui.pageSkills:SetHidden(true)
        ui.promptLabel:SetHidden(false)
        if S.lastError then
            ui.promptLabel:SetText(S.lastError)
        elseif isPending then
            ui.promptLabel:SetText(string_format(S.STR.STATUS_SENT, partsCount))
        elseif data then
            ui.promptLabel:SetText(S.STR.LOADING_TAB)
        else
            ui.promptLabel:SetText(S.STR.STATUS_READY)
        end
        return
    end

    ui.promptLabel:SetHidden(true)
    ui.pageOverview:SetHidden(S.activeTab ~= 1)
    ui.pageGear:SetHidden(S.activeTab ~= 2)
    ui.pageSkills:SetHidden(S.activeTab ~= 3)

    if S.activeTab == 1 then
        RenderOverviewTab(ui, entry, data)
    elseif S.activeTab == 2 then
        RenderGearTab(ui, data)
    else
        RenderSkillsTab(ui, data)
    end
end

function Inspect.OpenPanel()
    if not S.canInspect then return end
    if IsUnitInCombat("player") then return end
    if not S.scene then
        CreateInspectPanel()
    end
    if not S.scene then return end
    SCENE_MANAGER:Push(INSPECT_SCENE_NAME)
end

function Inspect.ClosePanel()
    if S.isOpen then
        SCENE_MANAGER:HideCurrentScene()
    end
end

-- ============================================================================
-- SUBMENU LAM2 (Créé UNIQUEMENT si Lead / CoLead d'Æternal, sinon nil)
-- ============================================================================

function Inspect.BuildLAMSubmenu()
    if not S.canInspect then return nil end
    return {
        type = "submenu",
        name = S.STR.SUBMENU_NAME,
        controls = {
            {
                type = "description",
                text = S.STR.SUBMENU_DESC,
            },
            {
                type = "button",
                name = S.STR.BTN_OPEN,
                tooltip = S.STR.BTN_OPEN_TIP,
                disabled = function()
                    return IsUnitInCombat("player")
                end,
                func = function()
                    Inspect.OpenPanel()
                end,
            },
        },
    }
end

-- ============================================================================
-- HOOKS & INITIALISATION
-- ============================================================================

function Inspect.OnGroupRosterUpdated()
    if not S.canInspect then return end
    RebuildRosterList()
    if S.isOpen then
        Inspect.RefreshPanel()
    end
end

function Inspect.OnCombatStateChanged()
    if not S.canInspect then return end
    if S.isOpen then
        Inspect.RefreshPanel()
        if S.keybindGroup then
            KEYBIND_STRIP:UpdateKeybindButtonGroup(S.keybindGroup)
        end
    end
end

function Inspect.Init()
    if S.initialized then return end
    S.initialized = true

    -- Vérification unique au chargement (0 boucle ; /reloadui si changement de rang)
    local myAcc = GetUnitDisplayName("player")
    S.canInspect = IsAccountAuthorizedLead(myAcc)

    -- Tout le groupe enregistre les protocoles pour pouvoir répondre aux Leads Æternal hors combat
    SetupInspectProtocols()

    -- Aucune ressource UI n'est créée au chargement (créée à la demande uniquement chez les Leads)
    if not S.canInspect then return end

    InitStrings()
    RebuildRosterList()
end