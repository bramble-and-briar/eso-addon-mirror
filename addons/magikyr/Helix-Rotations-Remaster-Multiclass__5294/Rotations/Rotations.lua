-- Rotations.lua (Helix Rotations - TEIL 1)
-- Lade-Reihenfolge laut Rotations.txt:
--   Localization.lua -> old priorityLists/default.lua (• Bei merciless_resolve: defaultDotOrder = 1,• Bei unstable_wall: defaultDotOrder = 3, (und ids = { 39053, 39052 }, statt { 39052, 39053 })• Bei barbed_trap: defaultDotOrder = 19,• Bei crystal_shards: defaultSpamOrder = 3,• Bei molten_whip: defaultSpamOrder = 5,• Bei force_shock: defaultSpamOrder = 7, is in skillbase.lua  -> SkillDatabase.lua -> StackData.lua -> Rotations.lua -> Rotations.xml

Rotations = Rotations or {}
Rotations.name = "Rotations"
Rotations.displayName = "Helix Rotations"
Rotations.version = 2
Rotations.addonVersionStr = "2.7.3"
Rotations.updateEventName = "HelixRotations_UpdateLoop"

-- Konstanten
local MIN_SLOT = 3
local MAX_SLOT = 8
local BAR_PRIMARY = 1
local BAR_BACKUP = 2
local BAR_WEREWOLF = 3
local MAX_MENU_SKILLS = 18 -- Maximale Skill-Einträge im /hr-Menü (Front + Back + Werwolf = 18)
local FALLBACK_ICON = "/esoui/art/treeicons/gamepad/progression_levelup_weaponswap.dds"

-- Zentrale Referenzen aus SkillDatabase.lua (mit defensiven Defaults)
local SKILL_GROUPS = (HelixSkillDB and HelixSkillDB.Groups) or {}
local FOCUS_GROUP = SKILL_GROUPS.merciless_resolve
local CRYSTAL_GROUP = SKILL_GROUPS.crystal_shards
local WHIP_GROUP = SKILL_GROUPS.molten_whip
local TRAP_GROUP = SKILL_GROUPS.barbed_trap
local STONE_GROUP = SKILL_GROUPS.stone_giant
local BOUND_GROUP = SKILL_GROUPS.bound_armaments
local CRUX_SPENDER_GROUP = SKILL_GROUPS.crux_spender
local OAKENSOUL_SET = (HelixSkillDB and HelixSkillDB.ItemSets and HelixSkillDB.ItemSets.oakensoul) or nil

local ID_MERCILESS_RESOLVE = (FOCUS_GROUP and FOCUS_GROUP.ids and FOCUS_GROUP.ids[1]) or 61919
local ID_MERCILESS_PROC = (FOCUS_GROUP and FOCUS_GROUP.procDisplayId) or 61930
local ID_CRYSTAL_SHARDS = (CRYSTAL_GROUP and CRYSTAL_GROUP.ids and CRYSTAL_GROUP.ids[1]) or 46324
local ID_CRYSTAL_PROC = (CRYSTAL_GROUP and CRYSTAL_GROUP.procDisplayId) or 114716
local ID_MOLTEN_WHIP = (WHIP_GROUP and WHIP_GROUP.ids and WHIP_GROUP.ids[1]) or 20805
local ID_BARBED_TRAP = (TRAP_GROUP and TRAP_GROUP.ids and TRAP_GROUP.ids[1]) or 40382

local HOTBAR_CONFIGS = {
    { category = HOTBAR_CATEGORY_PRIMARY, index = BAR_PRIMARY },
    { category = HOTBAR_CATEGORY_BACKUP,  index = BAR_BACKUP },
}
if HOTBAR_CATEGORY_WEREWOLF ~= nil then
    table.insert(HOTBAR_CONFIGS, { category = HOTBAR_CATEGORY_WEREWOLF, index = BAR_WEREWOLF })
end

-- Laufzeit-Zustand
Rotations.AbilityTimers = {}
Rotations.LastCastTime = {}
Rotations.WeaponSkillCache = {}      -- [abilityId] = true/false (API SKILL_TYPE_WEAPON)
Rotations.AbilityBars = {}           -- [abilityId] = { [1]=true, [2]=true, [3]=true }
Rotations.AbilitySlots = {}          -- [abilityId] = { [1]=slot, [2]=slot, [3]=slot }
Rotations.SlotKeys = {}              -- [slot] = "1", "S+2", ...
Rotations.SlottedAbilities = {}      -- [abilityId] = true
Rotations.AbilityMeta = {}           -- [abilityId] = { isCrafted, craftedId, unresolvedCrafted, name, icon, isKnownWW }
Rotations.OpenerDone = {}            -- [abilityId] = true
Rotations.InCombat = false
Rotations.LastCombatLeaveTime = 0
Rotations.LastTargetKey = ""
Rotations.testMode = false
-- Skill-, Champion- & Buff-IDs in Tooltips nur anzeigen, wenn /hrskilldebug aktiv ist
Rotations.skillDebugMode = false
Rotations.menuBuilt = false
Rotations.menuControlsCreated = false
Rotations.menuIsOpen = false
Rotations._refreshingMenu = false
Rotations._lastOverflowCount = nil
Rotations._lastUpdateErrTime = 0
Rotations.scanPending = false
Rotations.panel = nil
Rotations.skillSubmenuRefs = {}      -- [controlRefName] = slotIdx
Rotations.skillSlotIds = {}          -- [slotIdx] = abilityId
Rotations.skillPoolSize = 0
Rotations.IsOakensoulEquipped = false
Rotations.ExecThresholdCache = {}    -- [abilityId] = number (5..95) oder false
Rotations.LAWeavedThisGcd = false
Rotations.LastLATimeMs = 0
Rotations.ChannelEndTime = 0
Rotations.AbilityTimersByKey = {}    -- Familien-/Namens-Backup gegen ID-Wechsel
Rotations.DurationDescCache = {}     -- [abilityId] = number oder false
Rotations.LastSlotPressTime = 0
Rotations.LastSlotPressNum = nil
Rotations.LastSlotPressConfirmed = false
Rotations.DefaultStackRules = {}     -- Direkt aus StackData.lua (HelixStackDB.Rules)
Rotations.EffectiveStackRules = {}   -- DefaultStackRules + SavedVars customStackRules
Rotations.StackRulesBySkillId = {}   -- [abilityId] = effectiveRule
Rotations.StackRuleSources = {}      -- [key] = "default" | "override" | "new"
Rotations.StackExportSelection = {}  -- [key] = true/false (Checkbox-Auswahl im Export-Pool)
Rotations.StackExportSlotKeys = {}   -- [slotIdx] = key
Rotations.StackExportPoolSize = 8  -- skillbar fix performance
Rotations.StackEditorState = {
    query = "",
    name = "",
    threshold = 5,
    operator = ">=",
    target = "player",
    kind = "BUFF",
    only = false,
    skillIdStr = "",
    note = "",
}

-- Standardwerte für UI, globale Einstellungen und Profile
local defaultUISettings = {
    language = "auto",
    point = CENTER,
    relPoint = CENTER,
    offsetX = 0,
    offsetY = 150,
    iconSize = 75,
    unlocked = false,
    updateIntervalMs = 100,
    updateIntervalOocMs = 500,
    updateIntervalGroupMs = 180,
    showKeybind = true,
    showBarSwap = true,
    ultiSize = 58,
    ultiGap = 10,
    ultiSideGap = 8,
    ultiGlow = true,
    ultiShowCost = true,
    ultiShowBarLabel = true,
    showProcGlow = true,
    showBadge = true,
    laReminderEnabled = true,
    laReminderSide = "left",
    laReminderSize = 46,
    laReminderOffset = 8,
    laHideDuringChannel = true,
    laUseWeaponIcon = false,
}

local function GetDefaultProfileSettings()
    return {
        execThreshold = 0.25,
        healThreshold = 0.50,
        refreshBuffer = 0.0,
        useOpener = true,
        useBuiltinProcs = true,
        mercilessStacks = 4,
        whipOnlyAtFullStacks = true,
        whipStacks = 3,
        useStoneGiantHelper = true,
        stoneGiantTargetStacks = 3,
        weaponPriorityFirst = true,
        useResourceCheck = true,
        lowResourcePct = 20,
        talonsMinResourcePct = 45,
        talonsMinIntervalSec = 0,
        showHeavyAttackHint = true,
        haResourcePct = 15,
        haBuildMode = false,
		ultiDisplayMode = "OVERLAY",         -- "OFF", "OVERLAY", "INLINE", "BOTH"
        ultiBarMode = "BOTH_SIDE_BY_SIDE",   -- "BOTH_SIDE_BY_SIDE", "AUTO_BACK", "AUTO_FRONT", "FRONT", "BACK", "ACTIVE"
        ultiMinOverride = 0,                 -- 0 = echte Skill-Kosten
        ultiVisibility = "COMBAT_OR_TARGET", -- "COMBAT_OR_TARGET", "TARGET_ONLY", "ALWAYS"
        ultiAllowWerewolfRevert = false,
        detectOakensoul = true,
        useRequirementCheck = true,
        migratedV220 = true,
    }
end

local defaultSavedVars = {
    profiles = {
        ["Standard"] = {
            settings = GetDefaultProfileSettings(),
            skills = {},
        },
    },
    characterProfiles = {},
    characterEnabled = {}, -- [charId] = true/false (Standard: true)
    knownWerewolfSkills = {}, -- [abilityId] = { slot=..., name=..., icon=..., isCrafted=..., craftedId=... }
    customStackRules = {},    -- Ingame Overrides & neue Regeln (werden mit StackData.lua gemerged)
    pendingStackExport = {    -- Für Sync_StackData.bat vorgemerkte Regeln
        rules = {},
        exportedAt = "",
        sourceAddonVersion = "",
    },
    ui = defaultUISettings,
}

-- Hilfsfunktionen
local function Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return str:match("^%s*(.-)%s*$") or ""
end

local function CleanAbilityName(rawName)
    if type(rawName) ~= "string" or rawName == "" then
        return ""
    end
    local formatted = rawName
    if zo_strformat then
        formatted = zo_strformat("<<1>>", rawName) or rawName
    end
    formatted = formatted:gsub("%^[A-Za-z:,]+", "")
    return Trim(formatted)
end

local function LowerText(str)
    if type(str) ~= "string" or str == "" then
        return ""
    end
    if zo_strlower then
        return zo_strlower(str)
    end
    return string.lower(str)
end

local function ContainsAny(haystack, patterns)
    if haystack == "" or type(patterns) ~= "table" then
        return false
    end
    for _, p in ipairs(patterns) do
        if p ~= "" and string.find(haystack, p, 1, true) ~= nil then
            return true
        end
    end
    return false
end

local function IsMissingIcon(iconPath)
    return (not iconPath or iconPath == "" or string.find(iconPath, "icon_missing", 1, true) ~= nil)
end

local function DeepCopy(orig)
    if type(orig) ~= "table" then
        return orig
    end
    local copy = {}
    for k, v in pairs(orig) do
        copy[DeepCopy(k)] = DeepCopy(v)
    end
    return copy
end

local function GetNowSeconds()
    return GetGameTimeMilliseconds() / 1000
end

local function ChatMsg(text)
    d(HelixLang.L("PREFIX") .. tostring(text))
end

local function CollectCombinedPatterns(kind)
    local out, seen = {}, {}
    local function Append(list)
        if type(list) ~= "table" then return end
        for _, p in ipairs(list) do
            if type(p) == "string" and p ~= "" and not seen[p] then
                seen[p] = true
                table.insert(out, p)
            end
        end
    end
    Append(HelixLang.GetPatterns(kind))
    if HelixLang.DescPatterns then
        Append(HelixLang.DescPatterns.de and HelixLang.DescPatterns.de[kind])
        Append(HelixLang.DescPatterns.en and HelixLang.DescPatterns.en[kind])
    end
    return out
end

-- SkillDatabase.lua Helfer
local function IsProcId(abilityId)
    if not abilityId then
        return false
    end
    return HelixSkillDB.ProcIds and (HelixSkillDB.ProcIds[abilityId] == true) or false
end

local function GetCraftedId(abilityId)
    local meta = abilityId and Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId] or nil
    return meta and meta.craftedId or nil
end

--[[ UNUSED (v2.6.6)
local function GetSkillGroup(abilityId, lowerName)
    local craftedId = GetCraftedId(abilityId)
    local lName = lowerName
    if not lName and abilityId and abilityId > 0 then
        lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    end
    return HelixSkillDB.ResolveGroup(abilityId, lName, craftedId)
end
--]]

local function FindBestBuffByIds(buffTable, idList)
    if not buffTable or not buffTable.byId or type(idList) ~= "table" then
        return nil
    end
    local best = nil
    for _, bid in ipairs(idList) do
        local entry = buffTable.byId[bid]
        if entry then
            if not best or (entry.stacks or 1) > (best.stacks or 1)
                or ((entry.stacks or 1) == (best.stacks or 1) and (entry.endTime or 0) > (best.endTime or 0)) then
                best = entry
            end
        end
    end
    return best
end

local function GetActiveBarIndex()
    local activeCat = GetActiveHotbarCategory()
    if activeCat == HOTBAR_CATEGORY_PRIMARY then
        return BAR_PRIMARY, activeCat
    elseif activeCat == HOTBAR_CATEGORY_BACKUP then
        return BAR_BACKUP, activeCat
    elseif HOTBAR_CATEGORY_WEREWOLF ~= nil and activeCat == HOTBAR_CATEGORY_WEREWOLF then
        return BAR_WEREWOLF, activeCat
    end
    return nil, activeCat
end

local function GetBarCategoryForIndex(barIndex)
    if barIndex == BAR_PRIMARY then
        return HOTBAR_CATEGORY_PRIMARY
    elseif barIndex == BAR_BACKUP then
        return HOTBAR_CATEGORY_BACKUP
    elseif barIndex == BAR_WEREWOLF then
        return HOTBAR_CATEGORY_WEREWOLF
    end
    return nil
end

local LA_ACTION_RESULTS = {}
local function BuildLAActionResults()
    LA_ACTION_RESULTS = {}
    local names = {
        "ACTION_RESULT_BEGIN",
        "ACTION_RESULT_EFFECT_GAINED",
        "ACTION_RESULT_EFFECT_GAINED_DURATION",
        "ACTION_RESULT_DAMAGE",
        "ACTION_RESULT_CRITICAL_DAMAGE",
        "ACTION_RESULT_BLOCKED_DAMAGE",
        "ACTION_RESULT_MISS",
        "ACTION_RESULT_IMMUNE",
        "ACTION_RESULT_DODGED",
        "ACTION_RESULT_DEFLECTED",
    }
    for _, name in ipairs(names) do
        local val = _G[name]
        if val ~= nil then
            LA_ACTION_RESULTS[val] = true
        end
    end
end

local DOT_CAST_ACTION_RESULTS = {}
local function BuildDotCastActionResults()
    DOT_CAST_ACTION_RESULTS = {}
    local names = {
        "ACTION_RESULT_BEGIN",
        "ACTION_RESULT_EFFECT_GAINED",
        "ACTION_RESULT_EFFECT_GAINED_DURATION",
    }
    for _, name in ipairs(names) do
        local val = _G[name]
        if val ~= nil then
            DOT_CAST_ACTION_RESULTS[val] = true
        end
    end
end

-- Eichenseelenring-Erkennung über SkillDatabase.lua (setIds + fallbackNames)
local function IsOakensoulItem(itemLink)
    if type(itemLink) ~= "string" or itemLink == "" then
        return false
    end
    local fallbackNames = (OAKENSOUL_SET and OAKENSOUL_SET.fallbackNames) or { "eichenseelenring", "eichenseelen", "oakensoul" }
    local setIds = (OAKENSOUL_SET and OAKENSOUL_SET.setIds) or nil

    if GetItemLinkSetInfo then
        local ok, hasSet, setName, _, _, _, setId = pcall(GetItemLinkSetInfo, itemLink, false)
        if ok and hasSet then
            if type(setIds) == "table" and setId then
                for _, wantedId in ipairs(setIds) do
                    if wantedId == setId then
                        return true
                    end
                end
            end
            local lSet = LowerText(CleanAbilityName(setName))
            if ContainsAny(lSet, fallbackNames) then
                return true
            end
        end
    end
    if GetItemLinkName then
        local ok, itemName = pcall(GetItemLinkName, itemLink)
        if ok then
            local lName = LowerText(CleanAbilityName(itemName))
            if ContainsAny(lName, fallbackNames) then
                return true
            end
        end
    end
    return false
end

function Rotations.UpdateOakensoulState()
    if not GetItemLink or BAG_WORN == nil or EQUIP_SLOT_RING1 == nil or EQUIP_SLOT_RING2 == nil then
        Rotations.IsOakensoulEquipped = false
        return false
    end
    local r1 = GetItemLink(BAG_WORN, EQUIP_SLOT_RING1)
    local r2 = GetItemLink(BAG_WORN, EQUIP_SLOT_RING2)
    local equipped = IsOakensoulItem(r1) or IsOakensoulItem(r2)
    Rotations.IsOakensoulEquipped = equipped
    return equipped
end

local function IsOakensoulBarLocked()
    if not Rotations.IsOakensoulEquipped then
        return false
    end
    local sv = Rotations.sv
    if sv and type(sv.profiles) == "table" then
        local profile = Rotations.GetCurrentProfile()
        if profile and profile.settings and profile.settings.detectOakensoul == false then
            return false
        end
    end
    return true
end

local function IsSkillOnBarGroup(abilityId, activeBarIndex)
    local bars = Rotations.AbilityBars[abilityId]
    if not bars or not activeBarIndex then
        return false
    end
    if activeBarIndex == BAR_WEREWOLF then
        return bars[BAR_WEREWOLF] == true
    end
    if IsOakensoulBarLocked() then
        return bars[activeBarIndex] == true
    end
    return (bars[BAR_PRIMARY] == true or bars[BAR_BACKUP] == true)
end

local function SafeIsSlotToggled(slot, barCat)
    if not IsSlotToggled or not slot or not barCat then
        return false
    end
    local ok, toggled = pcall(IsSlotToggled, slot, barCat)
    return (ok and toggled == true)
end

local function SafeIsSlotBlocked(slot, barCat)
    if not IsSlotBlocked or not slot or not barCat then
        return false
    end
    local ok, blocked = pcall(IsSlotBlocked, slot, barCat)
    return (ok and blocked == true)
end


local function SafeHasRequirementFailure(slot, barCat)
    if not HasRequirementFailure or not slot or not barCat then
        return false
    end
    local ok, failed = pcall(HasRequirementFailure, slot, barCat)
    return (ok and failed == true)
end

local function SafeGetSlotAbilityInUse(slot, barCat)
    if not GetSlotAbilityInUse or not slot or not barCat then
        return false
    end
    local ok, inUse = pcall(GetSlotAbilityInUse, slot, barCat)
    return (ok and inUse == true)
end

local function IsSkillSlotLockedOrInUse(slots, activeBarIndex, activeCat)
    local checkBar = (slots[activeBarIndex] and activeBarIndex)
        or (slots[BAR_PRIMARY] and BAR_PRIMARY)
        or (slots[BAR_BACKUP] and BAR_BACKUP)
        or (slots[BAR_WEREWOLF] and BAR_WEREWOLF)
    local checkSlot = checkBar and slots[checkBar] or nil
    local checkCat = (checkBar == activeBarIndex) and activeCat or GetBarCategoryForIndex(checkBar)

    if not checkSlot or not checkCat then
        return false
    end
    if SafeIsSlotBlocked(checkSlot, checkCat) or SafeGetSlotAbilityInUse(checkSlot, checkCat) then
        return true
    end
    if GetSlotCooldownInfo then
        local ok, remain, duration = pcall(GetSlotCooldownInfo, checkSlot, checkCat)
        if ok and type(remain) == "number" and type(duration) == "number" and duration > 1100 and remain > 150 then
            return true
        end
    end
    return false
end


-- Normalisiert COMBAT_MECHANIC_FLAGS_* und POWERTYPE_* auf POWERTYPE_*
local function NormalizePowerType(mechanic)
    if mechanic == nil then
        return nil
    end
    if mechanic == POWERTYPE_MAGICKA or (COMBAT_MECHANIC_FLAGS_MAGICKA ~= nil and mechanic == COMBAT_MECHANIC_FLAGS_MAGICKA) then
        return POWERTYPE_MAGICKA
    end
    if mechanic == POWERTYPE_STAMINA or (COMBAT_MECHANIC_FLAGS_STAMINA ~= nil and mechanic == COMBAT_MECHANIC_FLAGS_STAMINA) then
        return POWERTYPE_STAMINA
    end
    if mechanic == POWERTYPE_HEALTH or (COMBAT_MECHANIC_FLAGS_HEALTH ~= nil and mechanic == COMBAT_MECHANIC_FLAGS_HEALTH) then
        return POWERTYPE_HEALTH
    end
    if mechanic == POWERTYPE_ULTIMATE or (COMBAT_MECHANIC_FLAGS_ULTIMATE ~= nil and mechanic == COMBAT_MECHANIC_FLAGS_ULTIMATE) then
        return POWERTYPE_ULTIMATE
    end
    return nil
end

local function GetPowerTypeShortName(powerType)
    if powerType == POWERTYPE_MAGICKA then return HelixLang.L("POWER_MAG") end
    if powerType == POWERTYPE_STAMINA then return HelixLang.L("POWER_STAM") end
    if powerType == POWERTYPE_HEALTH then return HelixLang.L("POWER_HP") end
    if powerType == POWERTYPE_ULTIMATE then return HelixLang.L("POWER_ULT") end
    return ""
end

local function GetPlayerResources()
    local mag, magMax = 0, 0
    local stam, stamMax = 0, 0
    local hp, hpMax = 0, 0
    local ult = 0
    if GetUnitPower then
        mag, magMax = GetUnitPower("player", POWERTYPE_MAGICKA)
        stam, stamMax = GetUnitPower("player", POWERTYPE_STAMINA)
        hp, hpMax = GetUnitPower("player", POWERTYPE_HEALTH)
        ult = GetUnitPower("player", POWERTYPE_ULTIMATE) or 0
    end
    mag, magMax = mag or 0, magMax or 0
    stam, stamMax = stam or 0, stamMax or 0
    hp, hpMax = hp or 0, hpMax or 0
    return {
        mag = mag,
        magMax = magMax,
        magPct = (magMax > 0) and (mag / magMax) or 1.0,
        stam = stam,
        stamMax = stamMax,
        stamPct = (stamMax > 0) and (stam / stamMax) or 1.0,
        hp = hp,
        hpMax = hpMax,
        hpPct = (hpMax > 0) and (hp / hpMax) or 1.0,
        ult = ult,
    }
end

-- Effektive Skill-Kosten + Ressourcen-Typ auslesen (inkl. Passives/Sets über GetSlotAbilityCost)
local function GetEffectiveSkillCost(abilityId, barIndex, slotNum)
    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    if meta and meta.unresolvedCrafted then
        return 0, nil
    end

    local barCat = GetBarCategoryForIndex(barIndex)
    if GetSlotAbilityCost and barCat and slotNum then
        local ok, cost, mechanic = pcall(GetSlotAbilityCost, slotNum, barCat)
        if ok and type(cost) == "number" and cost > 0 then
            local pType = NormalizePowerType(mechanic)
            if pType then
                return cost, pType
            end
        end
    end

    if GetAbilityCost then
        local ok, cost, mechanic = pcall(GetAbilityCost, abilityId)
        if ok and type(cost) == "number" and cost > 0 then
            local pType = NormalizePowerType(mechanic)
            if pType then
                return cost, pType
            end
        end
        local checks = {
            { COMBAT_MECHANIC_FLAGS_MAGICKA,  POWERTYPE_MAGICKA },
            { COMBAT_MECHANIC_FLAGS_STAMINA,  POWERTYPE_STAMINA },
            { COMBAT_MECHANIC_FLAGS_HEALTH,   POWERTYPE_HEALTH },
            { COMBAT_MECHANIC_FLAGS_ULTIMATE, POWERTYPE_ULTIMATE },
        }
        for _, pair in ipairs(checks) do
            if pair[1] ~= nil then
                local ok2, cost2, mech2 = pcall(GetAbilityCost, abilityId, pair[1])
                if ok2 and type(cost2) == "number" and cost2 > 0 then
                    local pType2 = NormalizePowerType(mech2) or pair[2]
                    return cost2, pType2
                end
            end
        end
    end
    return 0, nil
end

-- Effektive Ultimate-Kosten auslesen (berücksichtigt Passives/Sets falls verfügbar)
local function GetEffectiveUltimateCost(abilityId, barIndex, slotNum)
    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    if meta and meta.unresolvedCrafted then
        return 0
    end

    local barCat = GetBarCategoryForIndex(barIndex)
    local slot = slotNum or MAX_SLOT
    if GetSlotAbilityCost and barCat and slot then
        local ok, cost, mechanic = pcall(GetSlotAbilityCost, slot, barCat)
        if ok and type(cost) == "number" and cost > 0 then
            local pType = NormalizePowerType(mechanic)
            if slot == MAX_SLOT or not pType or pType == POWERTYPE_ULTIMATE then
                return cost
            end
        end
    end

    if GetAbilityCost then
        if COMBAT_MECHANIC_FLAGS_ULTIMATE ~= nil then
            local ok, cost, mechanic = pcall(GetAbilityCost, abilityId, COMBAT_MECHANIC_FLAGS_ULTIMATE)
            if ok and type(cost) == "number" and cost > 0 then
                local pType = NormalizePowerType(mechanic)
                if not pType or pType == POWERTYPE_ULTIMATE then
                    return cost
                end
            end
        end
        local ok2, cost2, mechanic2 = pcall(GetAbilityCost, abilityId)
        if ok2 and type(cost2) == "number" and cost2 > 0 then
            local pType2 = NormalizePowerType(mechanic2)
            if not pType2 or pType2 == POWERTYPE_ULTIMATE then
                return cost2
            end
        end
    end
    return 0
end

local function CanCastUltimate(abilityId, barIndex, slotNum, minOverride)
    local cost = GetEffectiveUltimateCost(abilityId, barIndex, slotNum)
    local required = cost
    if type(minOverride) == "number" and minOverride > 0 then
        required = minOverride
    end
    local currentUlt = (GetUnitPower and GetUnitPower("player", POWERTYPE_ULTIMATE)) or 0
    -- 0-Kosten-Schutz: Verhindert falsche Bereitschaft bei nicht auflösbaren Slots (Werwolf-Rückverwandlung ausgenommen)
    if required <= 0 and barIndex ~= BAR_WEREWOLF then
        return false, currentUlt, 0, 0
    end
    return currentUlt >= required, currentUlt, required, cost
end

-- Löst normale Skills UND Schriftlehre-Skills (ACTION_TYPE_CRAFTED_ABILITY) in echte Ability-IDs + Metadaten auf
local function ResolveSlotAbilityId(slot, hotbarCategory)
    local boundId = GetSlotBoundId(slot, hotbarCategory)
    if not boundId or boundId <= 0 then
        return 0, nil
    end

    local slotType = GetSlotType and GetSlotType(slot, hotbarCategory) or nil
    local isCrafted = (ACTION_TYPE_CRAFTED_ABILITY ~= nil and slotType == ACTION_TYPE_CRAFTED_ABILITY)
    local abilityId = boundId
    local resolved = true

    if isCrafted then
        local resolvedId = 0
        if GetAbilityIdForCraftedAbilityId then
            resolvedId = GetAbilityIdForCraftedAbilityId(boundId) or 0
        end
        if (not resolvedId or resolvedId <= 0) and GetCraftedAbilityRepresentativeAbilityId then
            resolvedId = GetCraftedAbilityRepresentativeAbilityId(boundId) or 0
        end

        if resolvedId and resolvedId > 0 then
            abilityId = resolvedId
        else
            resolved = false
        end
    end

    local fallbackName = ""
    local fallbackIcon = ""
    if isCrafted then
        if GetCraftedAbilityDisplayName then
            fallbackName = CleanAbilityName(GetCraftedAbilityDisplayName(boundId))
        end
        if GetCraftedAbilityIcon then
            local cIcon = GetCraftedAbilityIcon(boundId)
            if not IsMissingIcon(cIcon) then
                fallbackIcon = cIcon
            end
        end
    end

    local isCurrentBar = (hotbarCategory == nil) or (GetActiveHotbarCategory and hotbarCategory == GetActiveHotbarCategory())
    if isCurrentBar then
        if fallbackName == "" and GetSlotName then
            fallbackName = CleanAbilityName(GetSlotName(slot, hotbarCategory))
        end
        if fallbackIcon == "" and GetSlotTexture then
            local sIcon = GetSlotTexture(slot, hotbarCategory)
            if not IsMissingIcon(sIcon) then
                fallbackIcon = sIcon
            end
        end
    end

    local meta = {
        isCrafted = isCrafted,
        craftedId = isCrafted and boundId or nil,
        unresolvedCrafted = (isCrafted and not resolved),
        name = (fallbackName ~= "") and fallbackName or nil,
        icon = (fallbackIcon ~= "") and fallbackIcon or nil,
    }
    return abilityId, meta
end

local function GetCachedLowerAbilityName(abilityId)
    local meta = abilityId and Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    if meta and meta.lowerName then
        return meta.lowerName
    end
    local lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    if meta then
        meta.lowerName = lName
    end
    return lName
end

function Rotations.GetAbilityDisplayName(abilityId)
    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    local name = ""
    if not (meta and meta.unresolvedCrafted) then
        name = CleanAbilityName(GetAbilityName(abilityId))
    end
    if name == "" and meta then
        if meta.name and meta.name ~= "" then
            name = meta.name
        elseif meta.isCrafted and meta.craftedId then
            name = HelixLang.L("SKILL_CRAFTED_FALLBACK", meta.craftedId)
        end
    end
    if name == "" then
        local dbEntry = HelixSkillDB.GetByAbilityId(abilityId, meta and meta.craftedId or nil)
        if dbEntry and type(dbEntry.name) == "string" and dbEntry.name ~= "" then
            name = dbEntry.name
        end
    end
    if name == "" then
        name = HelixLang.L("SKILL_ID_FALLBACK", abilityId)
    end
    return name
end

function Rotations.GetAbilityDisplayIcon(abilityId)
    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    if not (meta and meta.unresolvedCrafted) then
        local icon = GetAbilityIcon(abilityId)
        if not IsMissingIcon(icon) then
            return icon
        end
    end
    if meta and meta.icon and not IsMissingIcon(meta.icon) then
        return meta.icon
    end
    return FALLBACK_ICON
end

function Rotations.GetAbilityApiDurationMs(abilityId)
    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    if meta and meta.unresolvedCrafted then
        return 0
    end
    return GetAbilityDuration(abilityId) or 0
end

function Rotations.GetAbilityDescriptionText(abilityId)
    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    if meta and meta.unresolvedCrafted then
        return ""
    end
    if not GetAbilityDescription then
        return ""
    end
    local rawDesc = GetAbilityDescription(abilityId)
    if type(rawDesc) ~= "string" or rawDesc == "" then
        return ""
    end
    local formatted = rawDesc
    if zo_strformat then
        formatted = zo_strformat("<<1>>", rawDesc) or rawDesc
    end
    formatted = formatted:gsub("%^[A-Za-z:,]+", "")
    return Trim(formatted)
end

local function CleanAbilityTextForParse(text)
    if type(text) ~= "string" or text == "" then
        return ""
    end
    local s = text
    -- Exakt 6 Hex-Zeichen entfernen, damit direkt folgende Ziffern (z.B. |cffffff40 %) erhalten bleiben
    s = s:gsub("|c%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("|t.-|t", "")
    s = s:gsub("%^[A-Za-z:,]+", "")
    s = s:gsub("\194\160", " ")
    s = s:gsub("\226\128\175", " ")
    s = s:gsub("%s+", " ")
    return LowerText(s)
end

function Rotations.GetAutoExecuteThresholdPct(abilityId)
    if not abilityId or abilityId <= 0 then
        return nil
    end
    local cached = Rotations.ExecThresholdCache and Rotations.ExecThresholdCache[abilityId]
    if cached ~= nil then
        return (cached ~= false) and cached or nil
    end
    local rawDesc = Rotations.GetAbilityDescriptionText(abilityId)
    local cleaned = CleanAbilityTextForParse(rawDesc)
    local found = nil
    if cleaned ~= "" then
        local patterns = CollectCombinedPatterns("execHp")
        for _, pattern in ipairs(patterns) do
            local pctStr = cleaned:match(pattern)
            local pct = pctStr and tonumber(pctStr) or nil
            if pct and pct >= 5 and pct <= 95 then
                found = math.floor(pct + 0.5)
                break
            end
        end
    end
    if Rotations.ExecThresholdCache then
        Rotations.ExecThresholdCache[abilityId] = (found ~= nil) and found or false
    end
    return found
end

local function GetEffectiveExecThreshold(abilityId, cfg, settings)
    if cfg and type(cfg.execHpPct) == "number" and cfg.execHpPct > 0 then
        return cfg.execHpPct / 100
    end
    local autoPct = Rotations.GetAutoExecuteThresholdPct(abilityId)
    if autoPct and autoPct > 0 then
        return autoPct / 100
    end
    return (settings and settings.execThreshold) or 0.25
end

-- Rollen-Erkennung über SkillDatabase.lua (ID-basiert + Sprach-/Fallback-Namen)
local function IsTrapName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.key == "barbed_trap"
end

local function IsTwoHandedAoEName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.weaponRole == "2H_AOE"
end

local function IsWeaponGroundAoEName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and (grp.weaponRole == "2H_AOE" or grp.weaponRole == "GROUND_AOE")
end

local function IsWeaponDotName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.weaponRole == "DOT"
end

local function IsWeaponExecuteName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.weaponRole == "EXEC"
end

local function IsWeaponSpamName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.weaponRole == "SPAM"
end

local function IsApiWeaponSkill(abilityId)
    if not abilityId or abilityId <= 0 then
        return false
    end
    local cached = Rotations.WeaponSkillCache and Rotations.WeaponSkillCache[abilityId]
    if cached ~= nil then
        return cached
    end
    local isWeapon = false
    if SKILL_TYPE_WEAPON ~= nil and GetSpecificSkillAbilityKeysByAbilityId then
        local ok, skillType = pcall(GetSpecificSkillAbilityKeysByAbilityId, abilityId)
        if ok and skillType == SKILL_TYPE_WEAPON then
            isWeapon = true
        end
    end
    if Rotations.WeaponSkillCache then
        Rotations.WeaponSkillCache[abilityId] = isWeapon
    end
    return isWeapon
end

local function IsWeaponSkill(abilityId, lowerName)
    if IsApiWeaponSkill(abilityId) then
        return true
    end
    local lName = lowerName or LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
    return grp ~= nil and grp.weapon == true
end

local function IsWeaponPriorityTier(abilityId, lowerName)
    local lName = lowerName or LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
    if grp and (grp.weaponPrio == true or grp.weapon == true) then
        return true
    end
    return IsApiWeaponSkill(abilityId)
end

local function IsTalonsName(lowerName, abilityId)
    return HelixSkillDB.HasRole(abilityId, "talons", lowerName, GetCraftedId(abilityId))
end

local function IsStoneGiantSkill(lowerName, abilityId)
    return HelixSkillDB.HasRole(abilityId, "stoneGiant", lowerName, GetCraftedId(abilityId))
end

local function IsMoltenWhipSkill(abilityId, lowerName)
    return HelixSkillDB.HasRole(abilityId, "whip", lowerName, GetCraftedId(abilityId))
end

local function IsFocusStackSkill(abilityId, lowerName)
    return HelixSkillDB.HasRole(abilityId, "focus", lowerName, GetCraftedId(abilityId))
end

local function IsBoundArmamentsSkill(lowerName, abilityId)
    return HelixSkillDB.HasRole(abilityId, "boundArmaments", lowerName, GetCraftedId(abilityId))
end

local function IsBuiltinStackSkill(abilityId, lowerName)
    return IsFocusStackSkill(abilityId, lowerName)
        or IsBoundArmamentsSkill(lowerName, abilityId)
        or IsMoltenWhipSkill(abilityId, lowerName)
        or IsStoneGiantSkill(lowerName, abilityId)
end

local function IsVampireToggleName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.vampire == "TOGGLE"
end

local function IsVampireUtilityName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.vampire == "UTILITY"
end

local function IsVampireSpamName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.vampire == "SPAM"
end

local function IsVampireDrainName(lowerName, abilityId)
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    return grp ~= nil and grp.vampire == "DRAIN"
end

local function IsPureHealingSkill(abilityId, lowerName)
    local lName = lowerName or LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
    if grp then
        if grp.noAutoHeal then
            return false
        end
        if grp.type == "HEALING" then
            return true
        end
    end
    -- Strenge Beschreibungs-Prüfung: muss heilen, darf keinen Schaden machen und keine Ulti erzeugen
    local desc = CleanAbilityTextForParse(Rotations.GetAbilityDescriptionText(abilityId))
    if desc == "" then
        return false
    end
    local doesHeal = ContainsAny(desc, CollectCombinedPatterns("healWords"))
    local doesDamage = ContainsAny(desc, CollectCombinedPatterns("damageWords"))
    local givesUlt = ContainsAny(desc, CollectCombinedPatterns("ultWords"))
    return (doesHeal and not doesDamage and not givesUlt)
end

local function GetEffectiveHealThreshold(cfg, settings)
    if cfg and type(cfg.healHpPct) == "number" and cfg.healHpPct > 0 then
        return cfg.healHpPct / 100
    end
    return (settings and settings.healThreshold) or 0.50
end

local function GetFallbackDurationSeconds(abilityId, lowerName)
    local lName = lowerName or (abilityId and LowerText(Rotations.GetAbilityDisplayName(abilityId))) or ""
    local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
    if grp then
        if type(grp.durationOverride) == "number" and grp.durationOverride > 0 then
            return grp.durationOverride
        end
        if type(grp.duration) == "number" and grp.duration > 0 then
            return grp.duration
        end
    end
    return 0
end

function Rotations.GetAutoDurationSeconds(abilityId)
    if not abilityId or abilityId <= 0 then
        return nil
    end
    local cached = Rotations.DurationDescCache and Rotations.DurationDescCache[abilityId]
    if cached ~= nil then
        return (cached ~= false) and cached or nil
    end

    local rawDesc = Rotations.GetAbilityDescriptionText(abilityId)
    local cleaned = CleanAbilityTextForParse(rawDesc)
    local found = nil

    if cleaned ~= "" then
        -- Tick-Intervalle, Cooldowns & Zeitfenster vorher entfernen
        cleaned = cleaned:gsub("einmal%s+alle%s+%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("once%s+every%s+%d+[%.%,]?%d*%s*seconds?", "")
        cleaned = cleaned:gsub("alle%s+%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("alle%s+%d+[%.%,]?%d*%s*sek%.?", "")
        cleaned = cleaned:gsub("every%s+%d+[%.%,]?%d*%s*seconds?", "")
        cleaned = cleaned:gsub("every%s+%d+[%.%,]?%d*%s*sec%.?", "")
        cleaned = cleaned:gsub("einmal%s+pro%s+%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("pro%s+%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("jede[nr]?%s+%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("innerhalb%s+von%s+%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("within%s+%d+[%.%,]?%d*%s*seconds?", "")
        cleaned = cleaned:gsub("abklingzeit[^%.]-%d+[%.%,]?%d*%s*sekunden?", "")
        cleaned = cleaned:gsub("cooldown[^%.]-%d+[%.%,]?%d*%s*seconds?", "")

        local patterns = CollectCombinedPatterns("duration")
        for _, pattern in ipairs(patterns) do
            local numStr = cleaned:match(pattern)
            if numStr then
                numStr = numStr:gsub(",", "."):gsub("%.$", "")
                local val = tonumber(numStr)
                if val and val >= 2 and val <= 120 then
                    found = val
                    break
                end
            end
        end
    end

    if Rotations.DurationDescCache then
        Rotations.DurationDescCache[abilityId] = (found ~= nil) and found or false
    end
    return found
end

local function NormalizeSkillFamilyKey(abilityId, rawLowerName)
    local lName = rawLowerName
    if not lName or lName == "" then
        lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    end
    local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
    if grp and type(grp.family) == "string" and grp.family ~= "" then
        return grp.family
    end
    if lName ~= "" and lName:sub(1, 7) ~= "skill #" then
        return "name:" .. lName
    end
    return "id:" .. tostring(abilityId)
end

local function SetSkillTimer(abilityId, expiresAt, rawLowerName)
    if not abilityId or abilityId <= 0 then
        return
    end
    Rotations.AbilityTimers[abilityId] = expiresAt
    local key = NormalizeSkillFamilyKey(abilityId, rawLowerName)
    if key then
        Rotations.AbilityTimersByKey[key] = expiresAt
    end
end

local function GetSkillTimer(abilityId)
    local byId = Rotations.AbilityTimers[abilityId] or 0
    local key = NormalizeSkillFamilyKey(abilityId)
    local byKey = (key and Rotations.AbilityTimersByKey[key]) or 0
    if byKey > byId then
        return byKey
    end
    return byId
end

local function GetFamilyCustomDuration(abilityId, targetKey)
    local profile = Rotations.GetCurrentProfile and Rotations.GetCurrentProfile() or nil
    if not profile or type(profile.skills) ~= "table" then
        return 0
    end
    local key = targetKey or NormalizeSkillFamilyKey(abilityId)
    for otherId, otherCfg in pairs(profile.skills) do
        if otherId ~= abilityId and type(otherCfg) == "table" and type(otherCfg.customDuration) == "number" and otherCfg.customDuration > 0 then
            if NormalizeSkillFamilyKey(otherId) == key then
                return otherCfg.customDuration
            end
        end
    end
    return 0
end

local function GetEffectiveSkillDurationSeconds(abilityId, cfg)
    -- 1. Manueller Override gewinnt immer (auch familienweit bei Element-ID-Wechsel)
    if cfg and type(cfg.customDuration) == "number" and cfg.customDuration > 0 then
        return cfg.customDuration, "Custom"
    end
    local apiSec = Rotations.GetAbilityApiDurationMs(abilityId) / 1000
    local famKey = NormalizeSkillFamilyKey(abilityId)
    local famCustom = GetFamilyCustomDuration(abilityId, famKey)
    if famCustom > 0 then
        if not (apiSec > famCustom and (abilityId == 39052 or abilityId == 39053 or famKey == "family:unstable_wall" or famKey == "family:wall_of_elements")) then
            return famCustom, "Custom"
        end
    end
    local descSec = Rotations.GetAutoDurationSeconds(abilityId) or 0
    local lowerName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))

    -- Sonderfälle aus SkillDatabase.lua (z. B. Werwolf: API liefert nur Angst-/Basisdauer)
    if grp and type(grp.durationOverride) == "number" and grp.durationOverride > 0 then
        return grp.durationOverride, "Fallback"
    end

    local fallbackSec = GetFallbackDurationSeconds(abilityId, lowerName)
    -- 2. API-Dauer nutzen, außer sie ist 0 / zu kurz gegenüber Beschreibung oder Fallback
    if apiSec >= 2 then
        if apiSec <= 3 and descSec >= 5 then
            return descSec, "Desc"
        elseif apiSec <= 3 and fallbackSec >= 5 then
            return fallbackSec, "Fallback"
        end
        return apiSec, "API"
    end
    -- 3. Beschreibung ("10 Sekunden lang" etc.)
    if descSec > 0 then
        return descSec, "Desc"
    end
    -- 4. Fallback aus SkillDatabase.lua (z. B. Falle 16s, Instabile Wand 14s, Blockade 15s)
    if fallbackSec > 0 then
        return fallbackSec, "Fallback"
    end
    -- 5. Kurze API-Dauer (> 0, < 2s) als letzter Ausweg
    if apiSec > 0 then
        return apiSec, "API"
    end
    return 0, "None"
end

local function GetTimerDurationForCast(slottedId, castId)
    local slottedCfg = Rotations.EnsureSkillConfig(slottedId)
    if slottedCfg and type(slottedCfg.customDuration) == "number" and slottedCfg.customDuration > 0 then
        return slottedCfg.customDuration, "Custom"
    end
    if castId and castId ~= slottedId then
        local profile = Rotations.GetCurrentProfile and Rotations.GetCurrentProfile() or nil
        local castCfg = profile and profile.skills and profile.skills[castId] or nil
        if castCfg and type(castCfg.customDuration) == "number" and castCfg.customDuration > 0 then
            return castCfg.customDuration, "Custom"
        end
    end
    local dur, src = GetEffectiveSkillDurationSeconds(slottedId, slottedCfg)
    if dur > 0 then
        return dur, src
    end
    if castId and castId ~= slottedId then
        return GetEffectiveSkillDurationSeconds(castId, nil)
    end
    return 0, "None"
end

local function EnsureSkillConfigFields(cfg)
    if type(cfg) ~= "table" then
        return cfg
    end
    if cfg.type == nil then cfg.type = "SPAM" end
    if cfg.priority == nil then cfg.priority = 60 end
    if cfg.dropHp == nil then cfg.dropHp = 0 end
    if cfg.customDuration == nil then cfg.customDuration = 0 end
    if cfg.openerOrder == nil then cfg.openerOrder = 0 end
    if cfg.procMode == nil then cfg.procMode = "NONE" end
    if cfg.procBuffName == nil then cfg.procBuffName = "" end
    if cfg.procStacks == nil then cfg.procStacks = 1 end
    if cfg.procOnly == nil then cfg.procOnly = false end
    if cfg.minResourcePct == nil then cfg.minResourcePct = 0 end
    if cfg.execHpPct == nil then cfg.execHpPct = 0 end
    if cfg.healHpPct == nil then cfg.healHpPct = 0 end
    if cfg.cruxMode == nil then cfg.cruxMode = "OFF" end         -- "OFF", "AT_LEAST", "BELOW"
    if cfg.cruxStacks == nil then cfg.cruxStacks = 3 end         -- 1..5 (Standard 3)
    if cfg.cruxOnly == nil then cfg.cruxOnly = false end         -- true = sonst überspringen
    if cfg.stackMode == nil then cfg.stackMode = "AUTO" end      -- "AUTO", "DISABLED", "AT_LEAST", "BELOW", "TARGET_AT_LEAST", "TARGET_BELOW"
    if cfg.stackThreshold == nil then cfg.stackThreshold = 0 end -- 0 = Auto / Profil-Standard, 1..10 = individuell
    if cfg.stackBuffName == nil then cfg.stackBuffName = "" end  -- leer = Auto-Erkennung
    if cfg.stackOnly == nil then cfg.stackOnly = false end       -- true = sonst überspringen
    return cfg
end

local function EnsureSavedVarsIntegrity()
    if type(Rotations.sv.profiles) ~= "table" then
        Rotations.sv.profiles = {}
    end
    if type(Rotations.sv.characterProfiles) ~= "table" then
        Rotations.sv.characterProfiles = {}
    end
    if type(Rotations.sv.characterEnabled) ~= "table" then
        Rotations.sv.characterEnabled = {}
    end
    if type(Rotations.sv.knownWerewolfSkills) ~= "table" then
        Rotations.sv.knownWerewolfSkills = {}
    end
    if type(Rotations.sv.customStackRules) ~= "table" then
        Rotations.sv.customStackRules = {}
    end
    if type(Rotations.sv.pendingStackExport) ~= "table" then
        Rotations.sv.pendingStackExport = {
            rules = {},
            exportedAt = "",
            sourceAddonVersion = "",
        }
    end
    if type(Rotations.sv.pendingStackExport.rules) ~= "table" then
        Rotations.sv.pendingStackExport.rules = {}
    end
    if type(Rotations.sv.pendingStackExport.exportedAt) ~= "string" then
        Rotations.sv.pendingStackExport.exportedAt = ""
    end
    if type(Rotations.sv.pendingStackExport.sourceAddonVersion) ~= "string" then
        Rotations.sv.pendingStackExport.sourceAddonVersion = ""
    end
    if type(Rotations.sv.ui) ~= "table" then
        Rotations.sv.ui = DeepCopy(defaultUISettings)
    else
        for k, v in pairs(defaultUISettings) do
            if Rotations.sv.ui[k] == nil then
                Rotations.sv.ui[k] = v
            end
        end
    end

    -- Gespeicherte Addon-Sprache direkt über Localization.lua anwenden
    HelixLang.SetLanguage(Rotations.sv.ui.language or "auto")

    if next(Rotations.sv.profiles) == nil then
        Rotations.sv.profiles["Standard"] = {
            settings = GetDefaultProfileSettings(),
            skills = {},
        }
    end

    for _, profile in pairs(Rotations.sv.profiles) do
        if type(profile.skills) ~= "table" then
            profile.skills = {}
        end
        if type(profile.settings) ~= "table" then
            profile.settings = GetDefaultProfileSettings()
        else
            if not profile.settings.migratedV220 then
                if profile.settings.ultiBarMode == "AUTO_FRONT" then
                    profile.settings.ultiBarMode = "BOTH_SIDE_BY_SIDE"
                end
                profile.settings.migratedV220 = true
            end
            for k, v in pairs(GetDefaultProfileSettings()) do
                if profile.settings[k] == nil then
                    profile.settings[k] = v
                end
            end
        end
        for skillId, skillCfg in pairs(profile.skills) do
            EnsureSkillConfigFields(skillCfg)
            -- Einmaliger Fix: veraltete 10s-Dauer bei allen Varianten von Instabile Wand & Elementare Blockade auf Auto zurücksetzen
            local famKey = NormalizeSkillFamilyKey(skillId)
            if (skillId == 39052 or skillId == 39053 or famKey == "family:unstable_wall" or famKey == "family:wall_of_elements") and skillCfg.customDuration == 10 then
                skillCfg.customDuration = 0
            end
        end
    end
end

-- Lookup-Tabellen aus OLD priorityLists/default.lua für Smart-Defaults
local defaultDotLookup = {}
local defaultSpamLookup = {}

local function BuildDefaultLookups()
    defaultDotLookup = {}
    defaultSpamLookup = {}

    if type(Rotations.Dots) == "table" then
        for idx, id in ipairs(Rotations.Dots) do
            if not IsProcId(id) then
                defaultDotLookup[id] = idx
            end
        end
    end

    if type(Rotations.Spammables) == "table" then
        for idx, id in ipairs(Rotations.Spammables) do
            if not IsProcId(id) then
                defaultSpamLookup[id] = idx
            end
        end
    end
end

-- Tastenbelegung robust & pcall-abgesichert über Action-Namen auslesen
local function GetSlotKeyText(slot)
    local actionName = "ACTION_BUTTON_" .. tostring(slot)
    local layerIdx, catIdx, actIdx
    if GetActionIndicesFromName then
        layerIdx, catIdx, actIdx = GetActionIndicesFromName(actionName)
    end
    if not layerIdx then
        layerIdx, catIdx, actIdx = 1, 2, slot + 7
    end

    local okBind, keyCode, mod1, mod2, mod3, mod4 = pcall(GetActionBindingInfo, layerIdx, catIdx, actIdx, 1)
    if not okBind or not keyCode or keyCode == KEY_INVALID then
        okBind, keyCode, mod1, mod2, mod3, mod4 = pcall(GetActionBindingInfo, layerIdx, catIdx, actIdx, 2)
    end
    if not okBind or not keyCode or keyCode == KEY_INVALID then
        return ""
    end

    local prefix = ""
    local mods = { mod1, mod2, mod3, mod4 }
    for _, mod in ipairs(mods) do
        if mod and mod ~= KEY_INVALID then
            if mod == KEY_CTRL then
                prefix = prefix .. "C+"
            elseif mod == KEY_ALT then
                prefix = prefix .. "A+"
            elseif mod == KEY_SHIFT then
                prefix = prefix .. "S+"
            end
        end
    end

    local keyName = GetKeyName(keyCode) or ""
    return prefix .. keyName
end

local function RefreshSlotKeys()
    Rotations.SlotKeys = {}
    for slot = MIN_SLOT, MAX_SLOT do
        Rotations.SlotKeys[slot] = GetSlotKeyText(slot)
    end
end

-- Profilverwaltung (Global gespeichert, pro Charakter zugeordnet)
function Rotations.GetProfileNames()
    local list = {}
    for name in pairs(Rotations.sv.profiles) do
        table.insert(list, name)
    end
    table.sort(list)
    return list
end

function Rotations.IsCharacterEnabled()
    if not Rotations.sv or type(Rotations.sv.characterEnabled) ~= "table" then
        return true
    end
    local charId = GetCurrentCharacterId()
    if Rotations.sv.characterEnabled[charId] == nil then
        Rotations.sv.characterEnabled[charId] = true
    end
    return Rotations.sv.characterEnabled[charId] == true
end

function Rotations.SetCharacterEnabled(state, silent)
    if not Rotations.sv then
        return
    end
    if type(Rotations.sv.characterEnabled) ~= "table" then
        Rotations.sv.characterEnabled = {}
    end
    local enabled = (state == true)
    Rotations.sv.characterEnabled[GetCurrentCharacterId()] = enabled

    if Rotations.ApplyUI then
        Rotations.ApplyUI()
    end
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(false)
    end

    if not silent then
        local charName = GetUnitName("player") or "Charakter"
        if enabled then
            ChatMsg(HelixLang.L("MSG_CHAR_ENABLED", charName))
        else
            ChatMsg(HelixLang.L("MSG_CHAR_DISABLED", charName))
        end
    end
end

function Rotations.GetActiveProfileName()
    local charId = GetCurrentCharacterId()
    local profileName = Rotations.sv.characterProfiles[charId]
    if not profileName or not Rotations.sv.profiles[profileName] then
        if Rotations.sv.profiles["Standard"] then
            profileName = "Standard"
        else
            profileName = next(Rotations.sv.profiles)
            if not profileName then
                profileName = "Standard"
                Rotations.sv.profiles[profileName] = {
                    settings = GetDefaultProfileSettings(),
                    skills = {},
                }
            end
        end
        Rotations.sv.characterProfiles[charId] = profileName
    end
    return profileName
end

function Rotations.GetCurrentProfile()
    local name = Rotations.GetActiveProfileName()
    local profile = Rotations.sv.profiles[name]
    if type(profile.skills) ~= "table" then
        profile.skills = {}
    end
    if type(profile.settings) ~= "table" then
        profile.settings = GetDefaultProfileSettings()
    end
    return profile
end

function Rotations.SetActiveProfile(profileName, skipMenuRefresh)
    if profileName and Rotations.sv.profiles[profileName] then
        Rotations.sv.characterProfiles[GetCurrentCharacterId()] = profileName
        Rotations.OpenerDone = {}
        Rotations.ScanHotbars(true)
        if not skipMenuRefresh then
            if Rotations.menuControlsCreated and Rotations.RefreshMenu then
                Rotations.RefreshMenu(true)
            end
            if Rotations.ApplyUI then
                Rotations.ApplyUI()
            end
        end
        return true
    end
    return false
end

function Rotations.CreateProfile(rawName, sourceProfileName, skipMenuRefresh)
    local newName = Trim(rawName)
    if newName == "" then
        ChatMsg(HelixLang.L("MSG_PROFILE_NAME_EMPTY"))
        return false
    end
    if Rotations.sv.profiles[newName] then
        ChatMsg(HelixLang.L("MSG_PROFILE_EXISTS", newName))
        return false
    end

    if sourceProfileName and Rotations.sv.profiles[sourceProfileName] then
        Rotations.sv.profiles[newName] = DeepCopy(Rotations.sv.profiles[sourceProfileName])
        ChatMsg(HelixLang.L("MSG_PROFILE_CLONED", sourceProfileName, newName))
    else
        Rotations.sv.profiles[newName] = {
            settings = GetDefaultProfileSettings(),
            skills = {},
        }
        ChatMsg(HelixLang.L("MSG_PROFILE_CREATED", newName))
    end

    Rotations.SetActiveProfile(newName, skipMenuRefresh)
    return true
end

function Rotations.RenameProfile(oldName, rawNewName, skipMenuRefresh)
    local newName = Trim(rawNewName)
    if newName == "" then
        ChatMsg(HelixLang.L("MSG_PROFILE_RENAME_EMPTY"))
        return false
    end
    if not oldName or not Rotations.sv.profiles[oldName] then
        return false
    end
    if Rotations.sv.profiles[newName] then
        ChatMsg(HelixLang.L("MSG_PROFILE_EXISTS", newName))
        return false
    end

    Rotations.sv.profiles[newName] = Rotations.sv.profiles[oldName]
    Rotations.sv.profiles[oldName] = nil

    for charId, assignedName in pairs(Rotations.sv.characterProfiles) do
        if assignedName == oldName then
            Rotations.sv.characterProfiles[charId] = newName
        end
    end

    ChatMsg(HelixLang.L("MSG_PROFILE_RENAMED", oldName, newName))
    if not skipMenuRefresh and Rotations.menuControlsCreated and Rotations.RefreshMenu then
        Rotations.RefreshMenu(false)
    end
    return true
end

function Rotations.DeleteProfile(profileName, skipMenuRefresh)
    local names = Rotations.GetProfileNames()
    if #names <= 1 then
        ChatMsg(HelixLang.L("MSG_PROFILE_LAST"))
        return false
    end
    if not profileName or not Rotations.sv.profiles[profileName] then
        return false
    end

    Rotations.sv.profiles[profileName] = nil
    local remaining = Rotations.GetProfileNames()
    local fallback = remaining[1] or next(Rotations.sv.profiles)

    for charId, assignedName in pairs(Rotations.sv.characterProfiles) do
        if assignedName == profileName then
            Rotations.sv.characterProfiles[charId] = fallback
        end
    end

    Rotations.OpenerDone = {}
    Rotations.ScanHotbars(true)
    ChatMsg(HelixLang.L("MSG_PROFILE_DELETED", profileName, fallback))
    if not skipMenuRefresh then
        if Rotations.menuControlsCreated and Rotations.RefreshMenu then
            Rotations.RefreshMenu(true)
        end
        if Rotations.ApplyUI then
            Rotations.ApplyUI()
        end
    end
    return true
end

local function GetDefaultStackThresholdForSkill(abilityId, lowerName, mode, settings)
    if IsFocusStackSkill(abilityId, lowerName) then
        return settings and settings.mercilessStacks or 4
    end
    if IsMoltenWhipSkill(abilityId, lowerName) then
        return settings and settings.whipStacks or 3
    end
    if IsStoneGiantSkill(lowerName, abilityId) and (mode == "TARGET_AT_LEAST" or mode == "TARGET_BELOW") then
        return settings and settings.stoneGiantTargetStacks or 3
    end
    if IsBoundArmamentsSkill(lowerName, abilityId) then
        return 4
    end
    return settings and settings.mercilessStacks or 4
end

-- ============================================================================
-- StackData.lua Datenbank, SavedVars-Overrides, Auto-Cleanup & Export 
-- ============================================================================
local function NormalizeStackRuleKey(rawKey)
    if type(rawKey) == "number" then
        local n = math.floor(rawKey)
        if n > 0 then
            return n
        end
        return nil
    end
    local s = Trim(tostring(rawKey or ""))
    if s == "" then
        return nil
    end
    local asNum = tonumber(s)
    if asNum and asNum > 0 and math.floor(asNum) == asNum then
        return math.floor(asNum)
    end
    return LowerText(s)
end

local function FormatStackRuleKey(key)
    if type(key) == "number" then
        return string.format("[%d]", key)
    end
    return string.format('"%s"', tostring(key or ""))
end

local function NormalizeStringList(rawList)
    local out, seen = {}, {}
    if type(rawList) == "table" then
        for _, v in ipairs(rawList) do
            local s = LowerText(Trim(tostring(v or "")))
            if s ~= "" and not seen[s] then
                seen[s] = true
                table.insert(out, s)
            end
        end
    end
    table.sort(out)
    return out
end

local function NormalizeNumberList(rawList)
    local out, seen = {}, {}
    if type(rawList) == "table" then
        for _, v in ipairs(rawList) do
            local n = tonumber(v)
            if n and n > 0 then
                local id = math.floor(n + 0.5)
                if not seen[id] then
                    seen[id] = true
                    table.insert(out, id)
                end
            end
        end
    end
    table.sort(out)
    return out
end

local function ParseSkillIdCsv(rawStr)
    local out, seen = {}, {}
    local s = Trim(tostring(rawStr or ""))
    if s ~= "" then
        for token in string.gmatch(s, "[^,;%s]+") do
            local n = tonumber(token)
            if n and n > 0 then
                local id = math.floor(n + 0.5)
                if not seen[id] then
                    seen[id] = true
                    table.insert(out, id)
                end
            end
        end
    end
    table.sort(out)
    return out
end

local function NormalizeStackRule(key, rawRule)
    if type(rawRule) ~= "table" then
        return nil
    end
    local op = Trim(tostring(rawRule.operator or ">="))
    if op ~= "<" then
        op = ">="
    end
    local target = LowerText(Trim(tostring(rawRule.target or "player")))
    if target ~= "reticleover" then
        target = "player"
    end
    local kind = string.upper(Trim(tostring(rawRule.kind or "BUFF")))
    if kind ~= "CRUX" then
        kind = "BUFF"
    end
    local thr = tonumber(rawRule.threshold) or 1
    thr = math.max(1, math.min(10, math.floor(thr + 0.5)))
    local procPrio = tonumber(rawRule.procPriority)
    if procPrio then
        procPrio = math.max(1, math.min(99, math.floor(procPrio + 0.5)))
    end
    local name = Trim(tostring(rawRule.name or ""))
    if name == "" then
        name = tostring(key)
    end
    local note = Trim(tostring(rawRule.note or ""))
    return {
        key = key,
        name = name,
        threshold = thr,
        operator = op,
        target = target,
        kind = kind,
        only = (rawRule.only == true),
        procPriority = procPrio,
        skillIds = NormalizeNumberList(rawRule.skillIds),
        matchNames = NormalizeStringList(rawRule.matchNames),
        note = note,
    }
end

local function SerializeStackRuleForSV(rule)
    return {
        name = rule.name,
        threshold = rule.threshold,
        operator = rule.operator,
        target = rule.target,
        kind = rule.kind,
        only = (rule.only == true),
        procPriority = rule.procPriority,
        skillIds = DeepCopy(rule.skillIds or {}),
        matchNames = DeepCopy(rule.matchNames or {}),
        note = rule.note or "",
    }
end


local function StackListsEqual(a, b)
    a = a or {}
    b = b or {}
    if #a ~= #b then
        return false
    end
    for i = 1, #a do
        if a[i] ~= b[i] then
            return false
        end
    end
    return true
end

local function StackRulesAreEqual(a, b)
    if not a or not b then
        return false
    end
    if a.name ~= b.name then return false end
    if a.threshold ~= b.threshold then return false end
    if a.operator ~= b.operator then return false end
    if a.target ~= b.target then return false end
    if a.kind ~= b.kind then return false end
    if (a.only == true) ~= (b.only == true) then return false end
    if (a.procPriority or 0) ~= (b.procPriority or 0) then return false end -- <-- NEU
    if (a.note or "") ~= (b.note or "") then return false end
    if not StackListsEqual(a.skillIds, b.skillIds) then return false end
    if not StackListsEqual(a.matchNames, b.matchNames) then return false end
    return true
end


local function GetCurrentTimestampStr()
    local datePart = ""
    local timePart = ""
    if GetDateStringFromTimestamp and GetTimeStamp then
        local ok, res = pcall(GetDateStringFromTimestamp, GetTimeStamp())
        if ok and type(res) == "string" then
            datePart = res
        end
    end
    if GetTimeString then
        local ok, res = pcall(GetTimeString)
        if ok and type(res) == "string" then
            timePart = res
        end
    end
    if datePart ~= "" and timePart ~= "" then
        return datePart .. " " .. timePart
    elseif datePart ~= "" then
        return datePart
    elseif timePart ~= "" then
        return timePart
    end
    return tostring(GetTimeStamp and GetTimeStamp() or 0)
end

function Rotations.LoadDefaultStackRules()
    Rotations.DefaultStackRules = {}
    if type(HelixStackDB) == "table" and type(HelixStackDB.Rules) == "table" then
        for rawKey, rawRule in pairs(HelixStackDB.Rules) do
            local key = NormalizeStackRuleKey(rawKey)
            if key then
                local norm = NormalizeStackRule(key, rawRule)
                if norm then
                    Rotations.DefaultStackRules[key] = norm
                end
            end
        end
    end
end

function Rotations.RebuildEffectiveStackRules()
    Rotations.EffectiveStackRules = {}
    Rotations.StackRuleSources = {}
    Rotations.StackRulesBySkillId = {}

    for key, rule in pairs(Rotations.DefaultStackRules) do
        Rotations.EffectiveStackRules[key] = DeepCopy(rule)
        Rotations.StackRuleSources[key] = "default"
    end

    if Rotations.sv and type(Rotations.sv.customStackRules) == "table" then
        for rawKey, rawRule in pairs(Rotations.sv.customStackRules) do
            local key = NormalizeStackRuleKey(rawKey)
            if key then
                local norm = NormalizeStackRule(key, rawRule)
                if norm then
                    Rotations.EffectiveStackRules[key] = norm
                    if Rotations.DefaultStackRules[key] then
                        Rotations.StackRuleSources[key] = "override"
                    else
                        Rotations.StackRuleSources[key] = "new"
                    end
                end
            end
        end
    end

    for _, rule in pairs(Rotations.EffectiveStackRules) do
        if rule.kind ~= "CRUX" and type(rule.skillIds) == "table" then
            for _, skillId in ipairs(rule.skillIds) do
                if skillId and skillId > 0 then
                    Rotations.StackRulesBySkillId[skillId] = rule
                end
            end
        end
    end
end

function Rotations.CleanupIdenticalStackOverrides(silent)
    if not Rotations.sv then
        return 0
    end
    local removed = 0
    if type(Rotations.sv.customStackRules) == "table" then
        local toRemove = {}
        for rawKey, rawRule in pairs(Rotations.sv.customStackRules) do
            local key = NormalizeStackRuleKey(rawKey)
            local defRule = key and Rotations.DefaultStackRules[key] or nil
            if defRule then
                local norm = NormalizeStackRule(key, rawRule)
                if norm and StackRulesAreEqual(norm, defRule) then
                    table.insert(toRemove, rawKey)
                end
            end
        end
        for _, rk in ipairs(toRemove) do
            Rotations.sv.customStackRules[rk] = nil
            local nk = NormalizeStackRuleKey(rk)
            if nk then
                Rotations.StackExportSelection[nk] = nil
            end
            removed = removed + 1
        end
    end

    if type(Rotations.sv.pendingStackExport) == "table" and type(Rotations.sv.pendingStackExport.rules) == "table" then
        local expRemove = {}
        for rawKey, rawRule in pairs(Rotations.sv.pendingStackExport.rules) do
            local key = NormalizeStackRuleKey(rawKey)
            local defRule = key and Rotations.DefaultStackRules[key] or nil
            if defRule then
                local norm = NormalizeStackRule(key, rawRule)
                if norm and StackRulesAreEqual(norm, defRule) then
                    table.insert(expRemove, rawKey)
                end
            end
        end
        for _, rk in ipairs(expRemove) do
            Rotations.sv.pendingStackExport.rules[rk] = nil
        end
        if next(Rotations.sv.pendingStackExport.rules) == nil then
            Rotations.sv.pendingStackExport.exportedAt = ""
            Rotations.sv.pendingStackExport.sourceAddonVersion = ""
        end
    end

    if removed > 0 and not silent then
        ChatMsg(HelixLang.L("MSG_STACK_CLEANUP", removed))
    end
    return removed
end

local function CompareStackKeys(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then
        return ta == "number"
    end
    return a < b
end

function Rotations.GetStackOverrideAndNewKeys()
    local keys = {}
    for key, src in pairs(Rotations.StackRuleSources) do
        if src == "override" or src == "new" then
            table.insert(keys, key)
        end
    end
    table.sort(keys, CompareStackKeys)
    return keys
end

local function FindLinkedStackRule(abilityId, lowerName, cfg)
    if not Rotations.EffectiveStackRules then
        return nil
    end

    -- 1. Expliziter Name oder ID aus dem Skill-Untermenü
    local query = Trim(cfg and cfg.stackBuffName or "")
    if query ~= "" then
        local qKey = NormalizeStackRuleKey(query)
        if qKey and Rotations.EffectiveStackRules[qKey] and Rotations.EffectiveStackRules[qKey].kind ~= "CRUX" then
            return Rotations.EffectiveStackRules[qKey]
        end
        local lQuery = LowerText(query)
        for _, rule in pairs(Rotations.EffectiveStackRules) do
            if rule.kind ~= "CRUX" then
                if LowerText(rule.name or "") == lQuery then
                    return rule
                end
                if type(rule.matchNames) == "table" then
                    for _, mn in ipairs(rule.matchNames) do
                        if mn == lQuery then
                            return rule
                        end
                    end
                end
            end
        end
    end

    -- 2. Direkte Zuordnung über skillIds
    if abilityId and Rotations.StackRulesBySkillId and Rotations.StackRulesBySkillId[abilityId] then
        return Rotations.StackRulesBySkillId[abilityId]
    end

    -- 3. Namens-Abgleich über matchNames (lokalisierte / englische Namen)
    if lowerName and lowerName ~= "" then
        for _, rule in pairs(Rotations.EffectiveStackRules) do
            if rule.kind ~= "CRUX" and type(rule.matchNames) == "table" then
                for _, mn in ipairs(rule.matchNames) do
                    if mn ~= "" and string.find(lowerName, mn, 1, true) ~= nil then
                        return rule
                    end
                end
            end
        end
    end

    return nil
end

local CollectUnitBuffs, FindBuffInfo, FindBuffInfoAny

function Rotations.GetStackRuleLiveStatusText(rawKey)
    local key = NormalizeStackRuleKey(rawKey)
    if not key then
        return HelixLang.L("STACK_LIVE_INVALID")
    end
    local rule = Rotations.EffectiveStackRules[key]
    if not rule then
        return HelixLang.L("STACK_LIVE_MISSING", FormatStackRuleKey(key))
    end
    local now = GetNowSeconds()
    local unitTag = (rule.target == "reticleover") and "reticleover" or "player"
    if unitTag == "reticleover" and not DoesUnitExist("reticleover") then
        return HelixLang.L("STACK_LIVE_NO_TARGET")
    end
    local buffs = CollectUnitBuffs(unitTag)
    local info = nil
    if type(key) == "number" and buffs.byId[key] then
        info = buffs.byId[key]
    elseif type(key) == "string" and buffs.byName[key] then
        info = buffs.byName[key]
    end
    if not info and type(rule.matchNames) == "table" and #rule.matchNames > 0 then
        local found = FindBuffInfoAny(buffs, rule.matchNames, now)
        info = found
    end
    if not info and rule.name and rule.name ~= "" then
        local found = FindBuffInfo(buffs, rule.name, now)
        info = found
    end
    if info then
        local stacks = info.stacks or 1
        local rem = (info.endTime and info.endTime > 0) and math.max(0, info.endTime - now) or 999
        local hit = (rule.operator == "<") and (stacks < rule.threshold) or (stacks >= rule.threshold)
        return HelixLang.L("STACK_LIVE_HIT",
            unitTag, stacks, rem, rule.operator, rule.threshold,
            hit and HelixLang.L("STACK_LIVE_OK") or HelixLang.L("STACK_LIVE_WAIT")
        )
    end
    return HelixLang.L("STACK_LIVE_MISS", unitTag, rule.operator, rule.threshold)
end

function Rotations.LoadStackRuleIntoEditor(rawKey)
    local key = NormalizeStackRuleKey(rawKey)
    if not key then
        ChatMsg(HelixLang.L("MSG_STACK_INVALID_KEY"))
        return false
    end
    local rule = Rotations.EffectiveStackRules[key] or Rotations.DefaultStackRules[key]
    if not rule then
        ChatMsg(HelixLang.L("MSG_STACK_NOT_FOUND", FormatStackRuleKey(key)))
        return false
    end
    local idStrs = {}
    for _, sid in ipairs(rule.skillIds or {}) do
        table.insert(idStrs, tostring(sid))
    end
    Rotations.StackEditorState = {
        query = tostring(key),
        name = rule.name or "",
        threshold = rule.threshold or 5,
        operator = rule.operator or ">=",
        target = rule.target or "player",
        kind = rule.kind or "BUFF",
        only = (rule.only == true),
        skillIdStr = table.concat(idStrs, ", "),
        note = rule.note or "",
    }
    ChatMsg(HelixLang.L("MSG_STACK_LOADED", FormatStackRuleKey(key), rule.name or ""))
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(false)
    end
    return true
end

function Rotations.SaveCustomStackRule(rawKey, rawRule)
    if not Rotations.sv then
        return false
    end
    local key = NormalizeStackRuleKey(rawKey)
    if not key then
        ChatMsg(HelixLang.L("MSG_STACK_INVALID_KEY"))
        return false
    end
    local prev = Rotations.EffectiveStackRules[key] or Rotations.DefaultStackRules[key]
    local incoming = DeepCopy(rawRule or {})
    if Trim(tostring(incoming.name or "")) == "" then
        incoming.name = (prev and prev.name) or tostring(key)
    end
    if (type(incoming.skillIds) ~= "table" or #incoming.skillIds == 0) and prev and type(prev.skillIds) == "table" and #prev.skillIds > 0 then
        incoming.skillIds = DeepCopy(prev.skillIds)
    end
    if (type(incoming.matchNames) ~= "table" or #incoming.matchNames == 0) and prev and type(prev.matchNames) == "table" and #prev.matchNames > 0 then
        incoming.matchNames = DeepCopy(prev.matchNames)
    end
    local norm = NormalizeStackRule(key, incoming)
    if not norm then
        ChatMsg(HelixLang.L("MSG_STACK_NORM_FAIL"))
        return false
    end

    local defRule = Rotations.DefaultStackRules[key]
    if defRule and StackRulesAreEqual(norm, defRule) then
        Rotations.sv.customStackRules[key] = nil
        if Rotations.sv.pendingStackExport and Rotations.sv.pendingStackExport.rules then
            Rotations.sv.pendingStackExport.rules[key] = nil
        end
        Rotations.StackExportSelection[key] = nil
        Rotations.RebuildEffectiveStackRules()
        ChatMsg(HelixLang.L("MSG_STACK_EQUAL_CLEAN",
            FormatStackRuleKey(key), Rotations.GetStackRuleLiveStatusText(key)))
        if Rotations.RefreshMenu then
            Rotations.RefreshMenu(true)
        end
        return true
    end

    Rotations.sv.customStackRules[key] = SerializeStackRuleForSV(norm)
    Rotations.StackExportSelection[key] = true
    Rotations.RebuildEffectiveStackRules()
    local srcLabel = (Rotations.StackRuleSources[key] == "override")
        and HelixLang.L("STACK_SRC_OVERRIDE")
        or HelixLang.L("STACK_SRC_NEW")
    ChatMsg(HelixLang.L("MSG_STACK_SAVED",
        srcLabel, FormatStackRuleKey(key), norm.name, norm.operator, norm.threshold,
        Rotations.GetStackRuleLiveStatusText(key)))
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(true)
    end
    return true
end

function Rotations.DeleteCustomStackRule(rawKey)
    if not Rotations.sv then
        return false
    end
    local key = NormalizeStackRuleKey(rawKey)
    if not key then
        ChatMsg(HelixLang.L("MSG_STACK_INVALID_KEY"))
        return false
    end
    if not Rotations.sv.customStackRules[key] then
        ChatMsg(HelixLang.L("MSG_STACK_OV_MISSING", FormatStackRuleKey(key)))
        return false
    end
    Rotations.sv.customStackRules[key] = nil
    if Rotations.sv.pendingStackExport and Rotations.sv.pendingStackExport.rules then
        Rotations.sv.pendingStackExport.rules[key] = nil
        if next(Rotations.sv.pendingStackExport.rules) == nil then
            Rotations.sv.pendingStackExport.exportedAt = ""
            Rotations.sv.pendingStackExport.sourceAddonVersion = ""
        end
    end
    Rotations.StackExportSelection[key] = nil
    Rotations.RebuildEffectiveStackRules()
    local msg = Rotations.DefaultStackRules[key]
        and HelixLang.L("MSG_STACK_OV_DELETED", FormatStackRuleKey(key))
        or HelixLang.L("MSG_STACK_NEW_DELETED", FormatStackRuleKey(key))
    ChatMsg(msg)
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(true)
    end
    return true
end

function Rotations.ExportSelectedStackRules()
    if not Rotations.sv then
        return 0
    end
    if type(Rotations.sv.pendingStackExport) ~= "table" then
        Rotations.sv.pendingStackExport = { rules = {}, exportedAt = "", sourceAddonVersion = "" }
    end
    local exported = 0
    for _, key in ipairs(Rotations.GetStackOverrideAndNewKeys()) do
        if Rotations.StackExportSelection[key] and Rotations.sv.customStackRules[key] then
            Rotations.sv.pendingStackExport.rules[key] = DeepCopy(Rotations.sv.customStackRules[key])
            exported = exported + 1
        end
    end
    if exported == 0 then
        ChatMsg(HelixLang.L("MSG_STACK_EXPORT_NONE"))
        return 0
    end
    Rotations.sv.pendingStackExport.exportedAt = GetCurrentTimestampStr()
    Rotations.sv.pendingStackExport.sourceAddonVersion = Rotations.addonVersionStr
    ChatMsg(HelixLang.L("MSG_STACK_EXPORT_QUEUED", exported))
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(false)
    end
    return exported
end

function Rotations.ClearPendingStackExport()
    if not Rotations.sv then
        return
    end
    Rotations.sv.pendingStackExport = {
        rules = {},
        exportedAt = "",
        sourceAddonVersion = "",
    }
    ChatMsg(HelixLang.L("MSG_STACK_EXPORT_CLEARED"))
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(false)
    end
end

function Rotations.BuildStackDBStatusText()
    local defCount, ovCount, newCount, pendCount = 0, 0, 0, 0
    for _ in pairs(Rotations.DefaultStackRules or {}) do
        defCount = defCount + 1
    end
    for _, src in pairs(Rotations.StackRuleSources or {}) do
        if src == "override" then
            ovCount = ovCount + 1
        elseif src == "new" then
            newCount = newCount + 1
        end
    end
    local pendAt = ""
    if Rotations.sv and type(Rotations.sv.pendingStackExport) == "table" then
        if type(Rotations.sv.pendingStackExport.rules) == "table" then
            for _ in pairs(Rotations.sv.pendingStackExport.rules) do
                pendCount = pendCount + 1
            end
        end
        pendAt = Rotations.sv.pendingStackExport.exportedAt or ""
    end
    local pendInfo = (pendCount > 0 and pendAt ~= "") and string.format(" (Stand: %s)", pendAt) or ""
    return HelixLang.L("STACK_STATUS_TEXT", defCount, ovCount, newCount, pendCount, pendInfo)
end
-- ============================================================================

local function GetEffectiveStackThreshold(abilityId, lowerName, cfg, settings)
    if cfg and cfg.stackThreshold and cfg.stackThreshold > 0 then
        return math.floor(cfg.stackThreshold + 0.5)
    end
    local linkedRule = FindLinkedStackRule(abilityId, lowerName, cfg)
    if linkedRule and linkedRule.kind ~= "CRUX" and linkedRule.threshold and linkedRule.threshold > 0 then
        return math.max(1, math.floor(linkedRule.threshold + 0.5))
    end
    local mode = cfg and cfg.stackMode or "AUTO"
    return math.max(1, math.floor((GetDefaultStackThresholdForSkill(abilityId, lowerName, mode, settings) or 1) + 0.5))
end

-- Auto-Erkennung nur für Smart-Defaults bei neu erkannten Skills:
-- Rückgabe: "AT_LEAST" (Krux-Verbraucher), "BELOW" (reiner Spam-Aufbauer) oder nil
function Rotations.DetectCruxRole(abilityId, skillType)
    local lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    if HelixSkillDB.HasRole(abilityId, "cruxSpender", lName, GetCraftedId(abilityId)) then
        return "AT_LEAST"
    end
    local rawDesc = Rotations.GetAbilityDescriptionText(abilityId)
    if rawDesc ~= "" then
        local d = CleanAbilityTextForParse(rawDesc)
        local hasCrux = ContainsAny(d, CollectCombinedPatterns("cruxWords"))
        if hasCrux then
            if ContainsAny(d, CollectCombinedPatterns("cruxConsume")) then
                return "AT_LEAST"
            end
            if skillType == "SPAM" and ContainsAny(d, CollectCombinedPatterns("cruxGen")) then
                return "BELOW"
            end
        end
    end
    return nil
end

-- Berechnet Smart-Defaults für einen Skill über SkillDatabase.lua & default.lua
local function ComputeSmartSkillDefaults(abilityId, slotHint)
    local slots = Rotations.AbilitySlots[abilityId] or {}
    local bars = Rotations.AbilityBars[abilityId] or {}
    local isWerewolfOnly = (bars[BAR_WEREWOLF] == true and not bars[BAR_PRIMARY] and not bars[BAR_BACKUP])
    local isUltimate = (slotHint == MAX_SLOT) or (slots[BAR_PRIMARY] == MAX_SLOT) or (slots[BAR_BACKUP] == MAX_SLOT) or (slots[BAR_WEREWOLF] == MAX_SLOT)

    local lowerName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local grp = HelixSkillDB.ResolveGroup(abilityId, lowerName, GetCraftedId(abilityId))
    local skillType = "SPAM"
    local priority = 60
    local dropHp = 0
    local customDuration = 0

    if isUltimate then
        skillType = "IGNORE"
        priority = 99
    elseif isWerewolfOnly then
        if grp and grp.werewolf then
            skillType = grp.type or "SPAM"
            priority = grp.priority or 50
        else
            local apiDur = Rotations.GetAbilityApiDurationMs(abilityId)
            if apiDur > 0 then
                skillType = "DOT"
                priority = 20
            else
                skillType = "SPAM"
                priority = 55
            end
        end
    elseif IsVampireToggleName(lowerName, abilityId) or IsVampireUtilityName(lowerName, abilityId) then
        skillType = "IGNORE"
        priority = 95
    elseif abilityId == ID_BARBED_TRAP or IsTrapName(lowerName, abilityId) then
        skillType = (TRAP_GROUP and TRAP_GROUP.type) or "DOT"
        priority = (TRAP_GROUP and TRAP_GROUP.priority) or 1
        customDuration = (TRAP_GROUP and TRAP_GROUP.duration) or 16
    elseif IsTwoHandedAoEName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "DOT"
        priority = (grp and grp.priority) or 2
    elseif IsWeaponGroundAoEName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "DOT"
        priority = (grp and grp.priority) or 3
    elseif IsWeaponDotName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "DOT"
        priority = (grp and grp.priority) or 4
    elseif IsWeaponExecuteName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "EXEC"
        priority = (grp and grp.priority) or 15
    elseif IsWeaponSpamName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "SPAM"
        priority = (grp and grp.priority) or 48
    elseif grp and grp.type == "PROC" then
        skillType = "PROC"
        priority = grp.priority or 1
    elseif grp and grp.execute and not grp.werewolf then
        skillType = grp.type or "EXEC"
        priority = grp.priority or 40
    elseif IsTalonsName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "DOT"
        priority = (grp and grp.priority) or 35
    elseif IsStoneGiantSkill(lowerName, abilityId) then
        skillType = (grp and grp.type) or "SPAM"
        priority = (grp and grp.priority) or 50
    elseif IsMoltenWhipSkill(abilityId, lowerName) then
        skillType = (grp and grp.type) or "SPAM"
        priority = (grp and grp.priority) or 55
    elseif IsVampireSpamName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "SPAM"
        priority = (grp and grp.priority) or 50
    elseif IsVampireDrainName(lowerName, abilityId) then
        skillType = (grp and grp.type) or "DOT"
        priority = (grp and grp.priority) or 28
      elseif grp and grp.type then
        skillType = grp.type
        if type(grp.priority) == "number" then
            priority = grp.priority
        elseif grp.defaultDotOrder then
            priority = 19 + grp.defaultDotOrder
        elseif grp.defaultSpamOrder then
            priority = 52 + grp.defaultSpamOrder
        elseif grp.type == "HEALING" then
            priority = 5
        elseif grp.type == "EXEC" then
            priority = 40
        elseif grp.type == "IGNORE" then
            priority = 95
        elseif grp.type == "DOT" then
            priority = 28
        else
            priority = 60
        end
    elseif IsPureHealingSkill(abilityId, lowerName) then
        skillType = "HEALING"
        priority = 5
    elseif IsApiWeaponSkill(abilityId) then
        local apiDuration = Rotations.GetAbilityApiDurationMs(abilityId)
        local channeled = false
        if GetAbilityCastInfo then
            channeled = GetAbilityCastInfo(abilityId)
        end
        if apiDuration > 0 and not (channeled and apiDuration <= 3000) then
            skillType = "DOT"
            priority = 6
        else
            skillType = "SPAM"
            priority = 48
        end
    elseif defaultDotLookup[abilityId] then
        skillType = "DOT"
        priority = 19 + defaultDotLookup[abilityId]
    elseif defaultSpamLookup[abilityId] then
        skillType = "SPAM"
        priority = 52 + defaultSpamLookup[abilityId]
    else
        local apiDuration = Rotations.GetAbilityApiDurationMs(abilityId)
        local channeled = false
        if GetAbilityCastInfo then
            channeled = GetAbilityCastInfo(abilityId)
        end

        if apiDuration > 0 and not (channeled and apiDuration <= 3000) then
            skillType = "DOT"
            priority = 28
        else
            skillType = "SPAM"
            priority = 60
        end
    end

    if type(Rotations.SkillsToDropAtHpPercent) == "table" and Rotations.SkillsToDropAtHpPercent[abilityId] then
        dropHp = Rotations.SkillsToDropAtHpPercent[abilityId]
    elseif grp and type(grp.dropHp) == "number" and grp.dropHp > 0 then
        dropHp = grp.dropHp
    end
    if customDuration == 0 and type(Rotations.AdditionalSkillDurations) == "table" and Rotations.AdditionalSkillDurations[abilityId] then
        customDuration = Rotations.AdditionalSkillDurations[abilityId]
    end

    local cruxMode = "OFF"
    local cruxStacks = 3
    local cruxOnly = false
    local cruxRole = Rotations.DetectCruxRole(abilityId, skillType)
    if cruxRole == "AT_LEAST" then
        cruxMode = "AT_LEAST"
        cruxStacks = 3
        cruxOnly = true
    elseif cruxRole == "BELOW" then
        cruxMode = "BELOW"
        cruxStacks = 3
        cruxOnly = false
    end

    local stackMode = "AUTO"
    local stackThreshold = 0
    if IsFocusStackSkill(abilityId, lowerName) then
        stackMode = (FOCUS_GROUP and FOCUS_GROUP.defaultStackMode) or "AT_LEAST"
        stackThreshold = 0 -- nutzt global settings.mercilessStacks, bis pro Skill geändert
    elseif IsBoundArmamentsSkill(lowerName, abilityId) then
        stackMode = (BOUND_GROUP and BOUND_GROUP.defaultStackMode) or "AT_LEAST"
        stackThreshold = 4
    end

    return {
        type = skillType,
        priority = priority,
        dropHp = dropHp,
        customDuration = customDuration,
        openerOrder = 0,
        procMode = "NONE",
        procBuffName = "",
        procStacks = 1,
        procOnly = false,
        minResourcePct = 0,
        execHpPct = 0,
        healHpPct = 0,
        cruxMode = cruxMode,
        cruxStacks = cruxStacks,
        cruxOnly = cruxOnly,
        stackMode = stackMode,
        stackThreshold = stackThreshold,
        stackBuffName = "",
        stackOnly = false,
    }
end

function Rotations.EnsureSkillConfig(abilityId, slotHint)
    if not abilityId or abilityId <= 0 or IsProcId(abilityId) then
        return nil
    end

    local profile = Rotations.GetCurrentProfile()
    local existing = profile.skills[abilityId]
    if existing then
        return EnsureSkillConfigFields(existing)
    end

    local defaults = ComputeSmartSkillDefaults(abilityId, slotHint)
    profile.skills[abilityId] = defaults
    return profile.skills[abilityId]
end

function Rotations.ReapplySmartDefaultsToProfile()
    local profile = Rotations.GetCurrentProfile()
    local count = 0
    for abilityId in pairs(Rotations.SlottedAbilities) do
        local defaults = ComputeSmartSkillDefaults(abilityId)
        local existing = profile.skills[abilityId]
        if existing then
            existing.type = defaults.type
            existing.priority = defaults.priority
            existing.dropHp = defaults.dropHp
            existing.customDuration = defaults.customDuration
            existing.cruxMode = defaults.cruxMode
            existing.cruxStacks = defaults.cruxStacks
            existing.cruxOnly = defaults.cruxOnly
            existing.stackMode = defaults.stackMode
            existing.stackThreshold = defaults.stackThreshold
        else
            profile.skills[abilityId] = defaults
        end
        count = count + 1
    end
    ChatMsg(HelixLang.L("MSG_SMART_APPLIED", count, Rotations.GetActiveProfileName()))
end


-- Vorschlag für typische Parse-Opener-Sequenz (Falle -> Zweihänder/Waffen-AoE -> 2 DoTs -> Ulti -> Peitsche)
function Rotations.ApplySuggestedOpener()
    local oakensoulLocked = IsOakensoulBarLocked()
    local activeBarIdx = GetActiveBarIndex()
    local humanIds = {}
    for abilityId in pairs(Rotations.SlottedAbilities) do
        local bars = Rotations.AbilityBars[abilityId] or {}
        local allowedBar
        if oakensoulLocked and (activeBarIdx == BAR_PRIMARY or activeBarIdx == BAR_BACKUP) then
            allowedBar = bars[activeBarIdx] == true
        else
            allowedBar = (bars[BAR_PRIMARY] == true or bars[BAR_BACKUP] == true)
        end
        if allowedBar then
            table.insert(humanIds, abilityId)
            local cfg = Rotations.EnsureSkillConfig(abilityId)
            cfg.openerOrder = 0
        end
    end
    table.sort(humanIds)

    local assigned = {}
    local used = {}
    local step = 1

    local function AssignSkill(abilityId, label)
        if not abilityId or used[abilityId] then
            return false
        end
        local cfg = Rotations.EnsureSkillConfig(abilityId)
        cfg.openerOrder = step
        used[abilityId] = true
        table.insert(assigned, string.format("%d. %s", step, label or Rotations.GetAbilityDisplayName(abilityId)))
        step = step + 1
        return true
    end

    -- 1. Falle
    for _, id in ipairs(humanIds) do
        if id == ID_BARBED_TRAP or IsTrapName(LowerText(Rotations.GetAbilityDisplayName(id)), id) then
            AssignSkill(id)
            break
        end
    end

    -- 2. Zweihänder-Fläche (bevorzugt) oder andere Waffen-Fläche
    local weaponPick = nil
    for _, id in ipairs(humanIds) do
        if not used[id] and IsTwoHandedAoEName(LowerText(Rotations.GetAbilityDisplayName(id)), id) then
            weaponPick = id
            break
        end
    end
    if not weaponPick then
        for _, id in ipairs(humanIds) do
            if not used[id] and IsWeaponGroundAoEName(LowerText(Rotations.GetAbilityDisplayName(id)), id) then
                weaponPick = id
                break
            end
        end
    end
    if weaponPick then
        AssignSkill(weaponPick)
    end

    -- 3. & 4. Zwei weitere DoTs (keine Krallen, keine Falle, keine Waffen-AoE)
    local dotCandidates = {}
    for _, id in ipairs(humanIds) do
        local cfg = Rotations.EnsureSkillConfig(id)
        local slots = Rotations.AbilitySlots[id] or {}
        local isUlt = (slots[BAR_PRIMARY] == MAX_SLOT or slots[BAR_BACKUP] == MAX_SLOT)
        local lName = LowerText(Rotations.GetAbilityDisplayName(id))
        if not used[id] and not isUlt and cfg.type == "DOT"
            and not IsTalonsName(lName, id)
            and not IsWeaponGroundAoEName(lName, id)
            and not IsTrapName(lName, id) then
            table.insert(dotCandidates, { id = id, prio = cfg.priority or 50 })
        end
    end
    table.sort(dotCandidates, function(a, b)
        if a.prio ~= b.prio then return a.prio < b.prio end
        return a.id < b.id
    end)
    for i = 1, math.min(2, #dotCandidates) do
        AssignSkill(dotCandidates[i].id)
    end

    -- 5. Ulti (bei Eichenseelenring nur aktive Bar; sonst Backbar bevorzugt, dann Frontbar)
    local ultBack, ultFront = nil, nil
    for _, id in ipairs(humanIds) do
        local slots = Rotations.AbilitySlots[id] or {}
        if not oakensoulLocked or activeBarIdx == BAR_BACKUP then
            if slots[BAR_BACKUP] == MAX_SLOT then ultBack = id end
        end
        if not oakensoulLocked or activeBarIdx == BAR_PRIMARY then
            if slots[BAR_PRIMARY] == MAX_SLOT then ultFront = id end
        end
    end
    if ultBack then
        AssignSkill(ultBack)
    elseif ultFront then
        AssignSkill(ultFront)
    end

    -- 6. Peitsche (falls ausgerüstet)
    for _, id in ipairs(humanIds) do
        if not used[id] and IsMoltenWhipSkill(id, LowerText(Rotations.GetAbilityDisplayName(id))) then
            AssignSkill(id)
            break
        end
    end

    Rotations.OpenerDone = {}
    if #assigned > 0 then
        ChatMsg(HelixLang.L("MSG_OPENER_SET", table.concat(assigned, " -> ")))
    else
        ChatMsg(HelixLang.L("MSG_OPENER_NONE_FOUND"))
    end
end

-- Alle Leisten einlesen (Frontbar, Backbar UND Werwolf-Leiste) + bekannte Werwolf-Skills sichern
function Rotations.ScanHotbars(skipMenuRefresh)
    RefreshSlotKeys()
    Rotations.UpdateOakensoulState()
    Rotations.ExecThresholdCache = {}
    Rotations.DurationDescCache = {}

    local newBars = {}
    local newSlots = {}
    local newSlotted = {}
    local newTimers = {}
    local newMeta = {}

    for _, barInfo in ipairs(HOTBAR_CONFIGS) do
        if barInfo.category ~= nil then
            for slot = MIN_SLOT, MAX_SLOT do
                local abilityId, meta = ResolveSlotAbilityId(slot, barInfo.category)
                if abilityId and abilityId > 0 and not IsProcId(abilityId) then
                    newBars[abilityId] = newBars[abilityId] or {}
                    newBars[abilityId][barInfo.index] = true

                    newSlots[abilityId] = newSlots[abilityId] or {}
                    newSlots[abilityId][barInfo.index] = slot

                    newSlotted[abilityId] = true
                    newTimers[abilityId] = Rotations.AbilityTimers[abilityId] or 0

                    if not newMeta[abilityId] then
                        newMeta[abilityId] = meta
                    elseif meta then
                        if not newMeta[abilityId].name and meta.name then
                            newMeta[abilityId].name = meta.name
                        end
                        if not newMeta[abilityId].icon and meta.icon then
                            newMeta[abilityId].icon = meta.icon
                        end
                    end

                     -- Werwolf-Skills dauerhaft merken (pro Slot nur den aktuell ausgerüsteten Skill behalten)
                    if barInfo.index == BAR_WEREWOLF and slot ~= MAX_SLOT and Rotations.sv and Rotations.sv.knownWerewolfSkills then
                        for oldWwId, oldInfo in pairs(Rotations.sv.knownWerewolfSkills) do
                            if oldWwId ~= abilityId and oldInfo and oldInfo.slot == slot then
                                Rotations.sv.knownWerewolfSkills[oldWwId] = nil
                            end
                        end
                        Rotations.sv.knownWerewolfSkills[abilityId] = {
                            slot = slot,
                            name = (meta and meta.name) or CleanAbilityName(GetAbilityName(abilityId)),
                            icon = (meta and meta.icon) or GetAbilityIcon(abilityId),
                            isCrafted = meta and meta.isCrafted or false,
                            craftedId = meta and meta.craftedId or nil,
                        }
                    end
                end
            end
        end
    end

    -- Bereits früher gesehene Werwolf-Skills NUR in Menschengestalt für das /hr-Menü einmischen
    local activeBarNow = GetActiveBarIndex()
    if activeBarNow ~= BAR_WEREWOLF and Rotations.sv and Rotations.sv.knownWerewolfSkills then
        for abilityId, info in pairs(Rotations.sv.knownWerewolfSkills) do
            if not newBars[abilityId] then
                newBars[abilityId] = { [BAR_WEREWOLF] = true }
                newSlots[abilityId] = { [BAR_WEREWOLF] = info.slot or MIN_SLOT }
                newSlotted[abilityId] = true
                newTimers[abilityId] = Rotations.AbilityTimers[abilityId] or 0
                newMeta[abilityId] = {
                    isCrafted = info.isCrafted or false,
                    craftedId = info.craftedId,
                    unresolvedCrafted = false,
                    name = (info.name and info.name ~= "") and info.name or nil,
                    icon = (info.icon and not IsMissingIcon(info.icon)) and info.icon or nil,
                    isKnownWW = true,
                }
            end
        end
    end

    local newWeaponCache = {}
    for abilityId in pairs(newSlotted) do
        newWeaponCache[abilityId] = false
        if SKILL_TYPE_WEAPON ~= nil and GetSpecificSkillAbilityKeysByAbilityId then
            local ok, skillType = pcall(GetSpecificSkillAbilityKeysByAbilityId, abilityId)
            if ok and skillType == SKILL_TYPE_WEAPON then
                newWeaponCache[abilityId] = true
            end
        end
    end

    Rotations.AbilityBars = newBars
    Rotations.AbilitySlots = newSlots
    Rotations.SlottedAbilities = newSlotted
    local nowScan = GetNowSeconds()
    for oldId, oldExp in pairs(Rotations.AbilityTimers) do
        if oldExp and oldExp > nowScan and (not newTimers[oldId] or oldExp > newTimers[oldId]) then
            newTimers[oldId] = oldExp
        end
    end
    for key, exp in pairs(Rotations.AbilityTimersByKey) do
        if not exp or exp <= nowScan then
            Rotations.AbilityTimersByKey[key] = nil
        end
    end
    Rotations.AbilityTimers = newTimers
    Rotations.AbilityMeta = newMeta
    Rotations.WeaponSkillCache = newWeaponCache

    for abilityId in pairs(newSlotted) do
        Rotations.EnsureSkillConfig(abilityId)
    end

    if not skipMenuRefresh and Rotations.menuIsOpen and Rotations.menuControlsCreated and Rotations.RefreshMenu then
        Rotations.RefreshMenu(true)
    end
end

function Rotations.ScheduleScan()
    if Rotations.scanPending then
        return
    end
    Rotations.scanPending = true
    zo_callLater(function()
        Rotations.scanPending = false
        Rotations.ScanHotbars()
    end, 150)
end

-- Menü-Refresh OHNE Löschung von profile.skills
function Rotations.RefreshHotbarsWithoutWipe()
    Rotations.ScanHotbars(true)
    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(true)
    end
    if Rotations.ApplyUI then
        Rotations.ApplyUI()
    end
    ChatMsg(HelixLang.L("MSG_BARS_RELOADED"))
end

-- Liest alle ausgerüsteten Skills komplett neu aus SkillDatabase.lua & StackData.lua aus und überschreibt die Profildaten
function Rotations.OverwriteProfileFromDatabase()
    Rotations.LoadDefaultStackRules()
    Rotations.CleanupIdenticalStackOverrides(true)
    Rotations.RebuildEffectiveStackRules()

    local profile = Rotations.GetCurrentProfile()
    Rotations.ScanHotbars(true)
    local count = 0
    for abilityId in pairs(Rotations.SlottedAbilities) do
        profile.skills[abilityId] = nil
        Rotations.EnsureSkillConfig(abilityId)
        count = count + 1
    end
    Rotations.OpenerDone = {}

    if Rotations.RefreshMenu then
        Rotations.RefreshMenu(true)
    end
    if Rotations.ApplyUI then
        Rotations.ApplyUI()
    end
    ChatMsg(HelixLang.L("MSG_SMART_APPLIED", count, Rotations.GetActiveProfileName()))
end



-- Kampfberechnungen & Buff-/Debuff-Scanner
local function IsEnemyInReticle()
    if not DoesUnitExist("reticleover") then
        return false, 1
    end
    if not IsUnitAttackable("reticleover") or IsUnitDead("reticleover") or AreUnitsCurrentlyAllied("player", "reticleover") then
        return false, 1
    end

    local isInvulnerable = GetUnitAttributeVisualizerEffectInfo(
        "reticleover",
        ATTRIBUTE_VISUAL_UNWAVERING_POWER,
        STAT_MITIGATION,
        ATTRIBUTE_HEALTH,
        POWERTYPE_HEALTH
    )
    if isInvulnerable then
        return false, 1
    end

    local currentHp, maxHp = GetUnitPower("reticleover", POWERTYPE_HEALTH)
    local hpPct = 1
    if maxHp and maxHp > 0 then
        hpPct = currentHp / maxHp
    end
    return true, hpPct
end

local BUFF_SCAN_POOL = {}
local BUFF_ENTRY_POOL = {}

function CollectUnitBuffs(unitTag)
    local container = BUFF_SCAN_POOL[unitTag]
    if not container then
        container = { byId = {}, byName = {} }
        BUFF_SCAN_POOL[unitTag] = container
    end
    local byId = container.byId
    local byName = container.byName
    for k in pairs(byId) do byId[k] = nil end
    for k in pairs(byName) do byName[k] = nil end

    if not DoesUnitExist(unitTag) then
        return container
    end

    local entryPool = BUFF_ENTRY_POOL[unitTag]
    if not entryPool then
        entryPool = {}
        BUFF_ENTRY_POOL[unitTag] = entryPool
    end
    local poolIdx = 0

    local function AcquireEntry(stacks, endTime)
        poolIdx = poolIdx + 1
        local e = entryPool[poolIdx]
        if not e then
            e = { stacks = stacks, endTime = endTime }
            entryPool[poolIdx] = e
        else
            e.stacks = stacks
            e.endTime = endTime
        end
        return e
    end

    local numBuffs = GetNumBuffs(unitTag)
    for i = 1, numBuffs do
        local rawName, _, timeEnding, _, stackCount, _, _, _, _, _, abilityId = GetUnitBuffInfo(unitTag, i)
        local stacks = stackCount or 0
        if stacks <= 0 then
            stacks = 1
        end
        local endTime = timeEnding or 0

        if abilityId then
            local prev = byId[abilityId]
            if not prev or stacks > prev.stacks or (stacks == prev.stacks and endTime > prev.endTime) then
                byId[abilityId] = AcquireEntry(stacks, endTime)
            end
        end

        local lName = LowerText(CleanAbilityName(rawName))
        if lName ~= "" then
            local prevN = byName[lName]
            if not prevN or stacks > prevN.stacks or (stacks == prevN.stacks and endTime > prevN.endTime) then
                byName[lName] = AcquireEntry(stacks, endTime)
            end
        end
    end
    return container
end


function FindBuffInfo(buffTable, queryStr, now)
    if not buffTable then
        return nil, 0, 0
    end
    local trimmed = Trim(queryStr)
    if trimmed == "" then
        return nil, 0, 0
    end
    local numId = tonumber(trimmed)
    local info = nil
    if numId and buffTable.byId[numId] then
        info = buffTable.byId[numId]
    else
        local lQuery = LowerText(trimmed)
        if buffTable.byName[lQuery] then
            info = buffTable.byName[lQuery]
        else
            for bName, bInfo in pairs(buffTable.byName) do
                if string.find(bName, lQuery, 1, true) ~= nil then
                    if not info or bInfo.stacks > info.stacks or (bInfo.stacks == info.stacks and bInfo.endTime > info.endTime) then
                        info = bInfo
                    end
                end
            end
        end
    end
    if not info then
        return nil, 0, 0
    end
    local remaining = (info.endTime and info.endTime > 0) and math.max(0, info.endTime - now) or 999
    return info, info.stacks or 1, remaining
end

function FindBuffInfoAny(buffTable, patterns, now)
    if type(patterns) ~= "table" then
        return nil, 0, 0
    end
    for _, pat in ipairs(patterns) do
        local info, stacks, remaining = FindBuffInfo(buffTable, pat, now)
        if info then
            return info, stacks, remaining
        end
    end
    return nil, 0, 0
end

local function EvaluateCustomProc(cfg, playerBuffs, targetDebuffs, now, refreshBuffer)
    local mode = cfg.procMode or "NONE"
    if mode == "NONE" then
        return false, nil
    end
    local query = Trim(cfg.procBuffName or "")
    local requiredStacks = cfg.procStacks or 1

    if mode == "PLAYER_BUFF_AT_LEAST" then
        if query == "" then return false, nil end
        local info, stacks = FindBuffInfo(playerBuffs, query, now)
        if info and stacks >= requiredStacks then
            return true, tostring(stacks)
        end
        return false, nil
    elseif mode == "PLAYER_BUFF_MISSING" then
        if query == "" then return false, nil end
        local info, stacks, remaining = FindBuffInfo(playerBuffs, query, now)
        if (not info) or stacks < requiredStacks or remaining <= refreshBuffer then
            return true, info and tostring(stacks) or "0"
        end
        return false, nil
    elseif mode == "TARGET_DEBUFF_MISSING" then
        if query == "" then return false, nil end
        local info, stacks, remaining = FindBuffInfo(targetDebuffs, query, now)
        if (not info) or stacks < requiredStacks or remaining <= refreshBuffer then
            return true, info and tostring(stacks) or "0"
        end
        return false, nil
    end
    return false, nil
end

local function GetCruxStacks(playerBuffs)
    if not playerBuffs then
        return 0
    end
    local cruxIds = (HelixSkillDB.SpecialBuffIds and HelixSkillDB.SpecialBuffIds.crux) or { 184220 }
    local byId = FindBestBuffByIds(playerBuffs, cruxIds)
    if byId then
        return byId.stacks or 1
    end
    -- Nur exakter Buff-Name, damit Set-/Passiv-Buffs (z.B. Kruxweber) keinen Fehlstack liefern
    if playerBuffs.byName then
        for _, word in ipairs(CollectCombinedPatterns("cruxWords")) do
            if playerBuffs.byName[word] then
                return playerBuffs.byName[word].stacks or 1
            end
        end
    end
    return 0
end

-- Rückgabe: triggered, blocked, badgeText
local function EvaluateSkillCrux(cfg, cruxStacks)
    if not cfg then
        return false, false, nil
    end
    local mode = cfg.cruxMode or "OFF"
    if mode == "OFF" then
        return false, false, nil
    end
    local req = math.max(1, math.floor((cfg.cruxStacks or 3) + 0.5))
    local only = (cfg.cruxOnly == true)
    local cur = cruxStacks or 0
    if mode == "AT_LEAST" then
        if cur >= req then
            return true, false, HelixLang.L("BADGE_CRUX", cur, req)
        end
        return false, only, nil
    elseif mode == "BELOW" then
        if cur < req then
            return true, false, HelixLang.L("BADGE_CRUX", cur, req)
        end
        return false, only, nil
    end
    return false, false, nil
end

local function FindSkillStackBuffInfo(abilityId, lowerName, cfg, mode, playerBuffs, targetDebuffs, now)
    local isTarget = (mode == "TARGET_AT_LEAST" or mode == "TARGET_BELOW")
    local tbl = isTarget and targetDebuffs or playerBuffs
    local query = Trim(cfg and cfg.stackBuffName or "")
    if query ~= "" then
        return FindBuffInfo(tbl, query, now)
    end
    local linkedRule = FindLinkedStackRule(abilityId, lowerName, cfg)
    if linkedRule and linkedRule.kind ~= "CRUX" and isTarget == (linkedRule.target == "reticleover") then
        local lInfo = nil
        if type(linkedRule.key) == "number" and tbl and tbl.byId and tbl.byId[linkedRule.key] then
            lInfo = tbl.byId[linkedRule.key]
        elseif type(linkedRule.key) == "string" and tbl and tbl.byName and tbl.byName[linkedRule.key] then
            lInfo = tbl.byName[linkedRule.key]
        end
        if lInfo then
            local rem = (lInfo.endTime and lInfo.endTime > 0) and math.max(0, lInfo.endTime - now) or 999
            return lInfo, lInfo.stacks or 1, rem
        end
        if type(linkedRule.matchNames) == "table" and #linkedRule.matchNames > 0 then
            local mInfo, mStacks, mRem = FindBuffInfoAny(tbl, linkedRule.matchNames, now)
            if mInfo then
                return mInfo, mStacks, mRem
            end
        end
        if linkedRule.name and linkedRule.name ~= "" then
            local nInfo, nStacks, nRem = FindBuffInfo(tbl, linkedRule.name, now)
            if nInfo then
                return nInfo, nStacks, nRem
            end
        end
    end
    if not isTarget and IsFocusStackSkill(abilityId, lowerName) and FOCUS_GROUP then
        local byId = FindBestBuffByIds(playerBuffs, FOCUS_GROUP.buffIds)
        if byId then
            local rem = (byId.endTime and byId.endTime > 0) and math.max(0, byId.endTime - now) or 999
            return byId, byId.stacks or 1, rem
        end
        -- return FindBuffInfoAny(playerBuffs, FOCUS_GROUP.buffFallbackNames, now) -- UNUSED
        return nil, 0, 0
    elseif not isTarget and IsMoltenWhipSkill(abilityId, lowerName) and WHIP_GROUP then
        local byId = FindBestBuffByIds(playerBuffs, WHIP_GROUP.buffIds)
        if byId then
            local rem = (byId.endTime and byId.endTime > 0) and math.max(0, byId.endTime - now) or 999
            return byId, byId.stacks or 1, rem
        end
        -- return FindBuffInfoAny(playerBuffs, WHIP_GROUP.buffFallbackNames, now) -- UNUSED
        return nil, 0, 0
    elseif not isTarget and IsBoundArmamentsSkill(lowerName, abilityId) and BOUND_GROUP then
        local byId = FindBestBuffByIds(playerBuffs, BOUND_GROUP.buffIds)
        if byId then
            local rem = (byId.endTime and byId.endTime > 0) and math.max(0, byId.endTime - now) or 999
            return byId, byId.stacks or 1, rem
        end
        -- return FindBuffInfoAny(playerBuffs, BOUND_GROUP.buffFallbackNames, now) -- UNUSED
        return nil, 0, 0
    elseif IsStoneGiantSkill(lowerName, abilityId) and STONE_GROUP then
        if isTarget then
            local byId = FindBestBuffByIds(targetDebuffs, STONE_GROUP.debuffIds)
            if byId then
                local rem = (byId.endTime and byId.endTime > 0) and math.max(0, byId.endTime - now) or 999
                return byId, byId.stacks or 1, rem
            end
            -- return FindBuffInfoAny(targetDebuffs, STONE_GROUP.debuffFallbackNames, now) -- UNUSED
            return nil, 0, 0
        end
        local byId = FindBestBuffByIds(playerBuffs, STONE_GROUP.buffIds)
        if byId then
            local rem = (byId.endTime and byId.endTime > 0) and math.max(0, byId.endTime - now) or 999
            return byId, byId.stacks or 1, rem
        end
        -- return FindBuffInfoAny(playerBuffs, STONE_GROUP.buffFallbackNames, now) -- UNUSED
        return nil, 0, 0
    end
    return FindBuffInfo(tbl, Rotations.GetAbilityDisplayName(abilityId), now)
end

-- Rückgabe: triggered, blocked, badgeText, isImmediateProc
local function EvaluateSkillStacks(abilityId, lowerName, cfg, playerBuffs, targetDebuffs, settings, now, refreshBuffer)
    if not cfg then
        return false, false, nil, false
    end
    local mode = cfg.stackMode or "AUTO"
    if mode == "DISABLED" then
        return false, false, nil, false
    end
    local linkedRule = nil
    local only = (cfg.stackOnly == true)
    if mode == "AUTO" then
        linkedRule = FindLinkedStackRule(abilityId, lowerName, cfg)
        if not linkedRule or linkedRule.kind == "CRUX" then
            return false, false, nil, false
        end
        if linkedRule.target == "reticleover" then
            mode = (linkedRule.operator == "<") and "TARGET_BELOW" or "TARGET_AT_LEAST"
        else
            mode = (linkedRule.operator == "<") and "BELOW" or "AT_LEAST"
        end
        only = (cfg.stackOnly == true) or (linkedRule.only == true)
    end
    local req
    if linkedRule and (not cfg.stackThreshold or cfg.stackThreshold <= 0) then
        req = math.max(1, math.floor((linkedRule.threshold or 1) + 0.5))
    else
        req = GetEffectiveStackThreshold(abilityId, lowerName, cfg, settings)
    end
    local info, stacks, remaining = FindSkillStackBuffInfo(abilityId, lowerName, cfg, mode, playerBuffs, targetDebuffs, now)
    local cur = info and (stacks or 1) or 0

    if mode == "AT_LEAST" or mode == "TARGET_AT_LEAST" then
        if info and cur >= req then
            return true, false, string.format("%d/%d", cur, req), true
        end
        return false, only, nil, true
    elseif mode == "BELOW" or mode == "TARGET_BELOW" then
        if (not info) or cur < req or remaining <= refreshBuffer then
            return true, false, string.format("%d/%d", cur, req), (cfg.type == "PROC")
        end
        return false, only, nil, false
    end
    return false, false, nil, false
end

local function IsDroppedByHp(cfg, hpPct)
    local dropHp = cfg and cfg.dropHp or 0
    return dropHp > 0 and hpPct <= dropHp
end

local function IsBetterTierCandidate(tier, prio, abilityId, bestTier, bestPrio, bestId)
    if tier < bestTier then
        return true
    end
    if tier == bestTier then
        if prio < bestPrio then
            return true
        end
        if prio == bestPrio and abilityId < bestId then
            return true
        end
    end
    return false
end

local function IsBetterCandidate(prio, abilityId, bestPrio, bestId)
    if prio < bestPrio then
        return true
    end
    if prio == bestPrio and abilityId < bestId then
        return true
    end
    return false
end

-- Bewertet Bezahlbarkeit, Reserve-Schwelle und Krallen-Sustain-Regeln
-- Rückgabe: affordable, isHealthy, isSoftSkipped, reason
local function EvaluateSkillResources(abilityId, cfg, barIdx, slotNum, lowerName, resources, settings, now, isFreeCharge)
    if not settings.useResourceCheck or isFreeCharge then
        return true, true, false, nil
    end

    local cost, powerType = GetEffectiveSkillCost(abilityId, barIdx, slotNum)
    if not powerType or cost <= 0 then
        return true, true, false, nil
    end

    local cur, pct = 0, 1.0
    if powerType == POWERTYPE_MAGICKA then
        cur, pct = resources.mag, resources.magPct
    elseif powerType == POWERTYPE_STAMINA then
        cur, pct = resources.stam, resources.stamPct
    elseif powerType == POWERTYPE_HEALTH then
        if resources.hp <= cost or resources.hpPct <= 0.25 then
            return false, false, false, "HP"
        end
        cur, pct = resources.hp, resources.hpPct
    else
        return true, true, false, nil
    end

    if cur < cost then
        return false, false, false, "COST"
    end

    -- Spezieller Krallen-Sustain-Schutz (DK Brennende/Erstickende/Dunkle Krallen)
    if IsTalonsName(lowerName, abilityId) then
        local minInterval = settings.talonsMinIntervalSec or 0
        if minInterval > 0 then
            local lastCast = Rotations.LastCastTime and Rotations.LastCastTime[abilityId] or -999
            if (now - lastCast) < minInterval then
                return true, false, true, "TALONS_CD"
            end
        end
        local talonsPct = (cfg and (cfg.minResourcePct or 0) > 0) and (cfg.minResourcePct / 100) or ((settings.talonsMinResourcePct or 45) / 100)
        if talonsPct > 0 and pct < talonsPct then
            return true, false, true, "TALONS_RES"
        end
    elseif cfg and (cfg.minResourcePct or 0) > 0 then
        if pct < (cfg.minResourcePct / 100) then
            return true, false, true, "MIN_PCT"
        end
    end

    local lowPct = (settings.lowResourcePct or 20) / 100
    if powerType == POWERTYPE_HEALTH then
        lowPct = math.max(lowPct, 0.35)
    end
    if lowPct > 0 and pct < lowPct then
        return true, false, false, "LOW"
    end

    return true, true, false, nil
end

-- Light-Attack-Erinnerung (Weaving / Animation Canceling) & Combat Events
local function HideLAReminder()
    if RotationsLAControl then
        RotationsLAControl:SetHidden(true)
    end
end

function Rotations.ApplyLAReminderLayout()
    local laCtrl = RotationsLAControl
    local mainCtrl = RotationsQueueControl
    if not laCtrl or not mainCtrl or not Rotations.sv or not Rotations.sv.ui then
        return
    end
    local ui = Rotations.sv.ui
    local laSize = ui.laReminderSize or 46
    local laGap = ui.laReminderOffset or 8
    local laSide = ui.laReminderSide or "left"

    laCtrl:ClearAnchors()
    if laSide == "right" then
        laCtrl:SetAnchor(LEFT, mainCtrl, RIGHT, laGap, 0)
    else
        laCtrl:SetAnchor(RIGHT, mainCtrl, LEFT, -laGap, 0)
    end
    laCtrl:SetDimensions(laSize, laSize)

    local lbl = RotationsLAControlLabel
    if lbl then
        local fontSize = math.max(12, math.floor(laSize * 0.42))
        lbl:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", fontSize))
    end
end

function Rotations.UpdateLAReminder(activeCat, isPreview)
    local laCtrl = RotationsLAControl
    if not laCtrl or not Rotations.sv or not Rotations.sv.ui then
        return
    end
    local ui = Rotations.sv.ui
    if not ui.laReminderEnabled then
        laCtrl:SetHidden(true)
        return
    end

    local nowSec = GetNowSeconds()
    local nowMs = GetGameTimeMilliseconds()

    if not isPreview then
        if ui.laHideDuringChannel and nowSec < (Rotations.ChannelEndTime or 0) then
            laCtrl:SetHidden(true)
            return
        end
        -- Sicherheits-Reset, falls LA gewebt aber danach 2,5 Sek. lang kein Skill gedrückt wurde
        if Rotations.LAWeavedThisGcd and (nowMs - (Rotations.LastLATimeMs or 0)) > 2500 then
            Rotations.LAWeavedThisGcd = false
        end
    end

    local isDone = (not isPreview) and (Rotations.LAWeavedThisGcd == true)
    local useWeaponIcon = (ui.laUseWeaponIcon == true)
    local tex = nil
    if useWeaponIcon and GetSlotTexture and activeCat then
        local ok, slotTex = pcall(GetSlotTexture, 1, activeCat)
        if ok and slotTex and not IsMissingIcon(slotTex) then
            tex = slotTex
        end
    end

    local bg = RotationsLAControlBg
    local icon = RotationsLAControlIcon
    local border = RotationsLAControlBorder
    local lbl = RotationsLAControlLabel

    local edgeR, edgeG, edgeB, edgeA
    local fillR, fillG, fillB, fillA
    if isDone then
        edgeR, edgeG, edgeB, edgeA = 0.25, 0.95, 0.45, 0.95
        fillR, fillG, fillB, fillA = 0.0, 0.18, 0.06, 0.78
    else
        edgeR, edgeG, edgeB, edgeA = 1.0, 0.78, 0.15, 1.0
        fillR, fillG, fillB, fillA = 0.22, 0.14, 0.0, 0.88
    end

    if tex and icon then
        icon:SetTexture(tex)
        icon:SetHidden(false)
        if bg then
            bg:SetCenterColor(0, 0, 0, 0.55)
            bg:SetEdgeColor(0, 0, 0, 0)
            bg:SetHidden(false)
        end
        if border then
            border:SetCenterColor(0, 0, 0, 0)
            border:SetEdgeColor(edgeR, edgeG, edgeB, edgeA)
            border:SetHidden(false)
        end
    else
        if icon then
            icon:SetHidden(true)
        end
        if border then
            border:SetHidden(true)
        end
        if bg then
            bg:SetCenterColor(fillR, fillG, fillB, fillA)
            bg:SetEdgeColor(edgeR, edgeG, edgeB, edgeA)
            bg:SetHidden(false)
        end
    end

    if lbl then
        lbl:SetText(HelixLang.L("UI_LA_LABEL"))
        if isDone then
            lbl:SetColor(0.55, 1.0, 0.65, 1)
        else
            lbl:SetColor(1.0, 0.95, 0.65, 1)
        end
        lbl:SetHidden(false)
    end

    laCtrl:SetAlpha(isDone and 0.42 or 1.0)
    laCtrl:SetHidden(false)
end

function Rotations.MarkLightAttackWeaved()
    local nowMs = GetGameTimeMilliseconds()
    if (nowMs - (Rotations.LastLATimeMs or 0)) < 300 then
        return
    end
    Rotations.LastLATimeMs = nowMs
    Rotations.LAWeavedThisGcd = true
    local activeBarIndex, activeCat = GetActiveBarIndex()
    if activeBarIndex and RotationsQueueControl and not RotationsQueueControl:IsHidden() and not (Rotations.sv.ui.unlocked or Rotations.testMode) then
        Rotations.UpdateLAReminder(activeCat, false)
    end
end

local function OnLACombatEvent(_, result, isError, _, _, actionSlotType)
    if isError then
        return
    end
    if ACTION_SLOT_TYPE_LIGHT_ATTACK == nil or actionSlotType ~= ACTION_SLOT_TYPE_LIGHT_ATTACK then
        return
    end
    if not LA_ACTION_RESULTS[result] then
        return
    end
    Rotations.MarkLightAttackWeaved()
end

local function OnDotCastCombatEvent(_, result, isError, abilityName, _, actionSlotType, _, _, _, _, _, _, _, _, _, _, abilityId)
    if isError or not abilityId or abilityId <= 0 or IsProcId(abilityId) then
        return
    end
    if ACTION_SLOT_TYPE_LIGHT_ATTACK ~= nil and actionSlotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then
        return
    end
    if ACTION_SLOT_TYPE_HEAVY_ATTACK ~= nil and actionSlotType == ACTION_SLOT_TYPE_HEAVY_ATTACK then
        return
    end
    if not DOT_CAST_ACTION_RESULTS[result] then
        return
    end
    if Rotations.LastSlotPressConfirmed then
        return
    end
    local now = GetNowSeconds()
    if (now - (Rotations.LastSlotPressTime or 0)) > 0.75 then
        return
    end

    local rawName = (type(abilityName) == "string" and abilityName ~= "") and abilityName or GetAbilityName(abilityId)
    local lName = LowerText(CleanAbilityName(rawName))
    local castKey = NormalizeSkillFamilyKey(abilityId, lName)
    local lastSlot = Rotations.LastSlotPressNum

    for slottedId in pairs(Rotations.SlottedAbilities) do
        local slots = Rotations.AbilitySlots and Rotations.AbilitySlots[slottedId] or nil
        local slotMatches = (lastSlot == nil) or (slots and (slots[BAR_PRIMARY] == lastSlot or slots[BAR_BACKUP] == lastSlot or slots[BAR_WEREWOLF] == lastSlot))
        if slotMatches and (slottedId == abilityId or NormalizeSkillFamilyKey(slottedId) == castKey) then
            local cfg = Rotations.EnsureSkillConfig(slottedId)
            if cfg and (cfg.type == "DOT" or cfg.type == "HEALING") then
                local duration = GetTimerDurationForCast(slottedId, abilityId)
                if duration > 0 then
                    Rotations.OpenerDone[slottedId] = true
                    Rotations.LastCastTime[slottedId] = now
                    SetSkillTimer(slottedId, now + duration, lName)
                    Rotations.LastSlotPressConfirmed = true
                end
            end
            break
        end
    end
end

-- Rendering (Haupt-Icon, HA-Hinweis, Dual-Ulti-Overlay)
local function RenderRecommendation(displayAbilityId, ownerAbilityId, activeBarIndex, isProc, badgeText, glowColor, forceGlow)
    local ctrl = RotationsQueueControl
    if not ctrl then
        return
    end

    local ui = Rotations.sv.ui
    local bars = Rotations.AbilityBars[ownerAbilityId]
    local slots = Rotations.AbilitySlots[ownerAbilityId]
    local onActiveBar = bars and bars[activeBarIndex] == true
    local slot = nil
    if slots then
        if activeBarIndex == BAR_WEREWOLF then
            slot = slots[BAR_WEREWOLF]
        else
            slot = onActiveBar and slots[activeBarIndex] or (slots[BAR_PRIMARY] or slots[BAR_BACKUP])
        end
    end

    local keyText = slot and (Rotations.SlotKeys[slot] or "") or ""

    RotationsQueueControlAlert:SetTexture(Rotations.GetAbilityDisplayIcon(displayAbilityId))
    RotationsQueueControlKey:SetText(ui.showKeybind and keyText or "")
    RotationsQueueControlKey:SetHidden(not ui.showKeybind)
    RotationsQueueControlBarSwap:SetAlpha((ui.showBarSwap and not IsOakensoulBarLocked() and activeBarIndex ~= BAR_WEREWOLF and not onActiveBar) and 0.75 or 0)

    local procGlow = RotationsQueueControlProcGlow
    if procGlow then
        if forceGlow or (isProc and ui.showProcGlow) then
            if glowColor then
                procGlow:SetEdgeColor(glowColor[1], glowColor[2], glowColor[3], glowColor[4] or 0.95)
            else
                procGlow:SetEdgeColor(1, 0.72, 0.1, 0.95)
            end
            procGlow:SetHidden(false)
        else
            procGlow:SetHidden(true)
        end
    end

    local badge = RotationsQueueControlBadge
    if badge then
        if ui.showBadge and badgeText and badgeText ~= "" then
            badge:SetText(badgeText)
            if glowColor then
                badge:SetColor(glowColor[1], glowColor[2], glowColor[3], 1)
            else
                badge:SetColor(1, 0.9, 0.35, 1)
            end
            badge:SetHidden(false)
        else
            badge:SetHidden(true)
        end
    end

    ctrl:SetHidden(false)
end

local function GetBarWeaponRestoreType(barIndex)
    if barIndex == BAR_WEREWOLF then
        return POWERTYPE_STAMINA
    end
    local equipSlot = (barIndex == BAR_BACKUP) and EQUIP_SLOT_BACKUP_MAIN or EQUIP_SLOT_MAIN_HAND
    if not GetItemWeaponType or BAG_WORN == nil or equipSlot == nil then
        return nil
    end
    local wType = GetItemWeaponType(BAG_WORN, equipSlot)
    if wType == WEAPONTYPE_FIRE_STAFF
        or wType == WEAPONTYPE_FROST_STAFF
        or wType == WEAPONTYPE_LIGHTNING_STAFF
        or wType == WEAPONTYPE_HEALING_STAFF then
        return POWERTYPE_MAGICKA
    end
    if wType == WEAPONTYPE_BOW
        or wType == WEAPONTYPE_DAGGER
        or wType == WEAPONTYPE_AXE
        or wType == WEAPONTYPE_HAMMER
        or wType == WEAPONTYPE_SWORD
        or wType == WEAPONTYPE_TWO_HANDED_AXE
        or wType == WEAPONTYPE_TWO_HANDED_HAMMER
        or wType == WEAPONTYPE_TWO_HANDED_SWORD then
        return POWERTYPE_STAMINA
    end
    return nil
end

-- Gibt die Leiste (BAR_PRIMARY / BAR_BACKUP / BAR_WEREWOLF) zurück, auf der HA die gewünschte Ressource regeneriert, oder nil falls keine passende Waffe ausgerüstet ist
local function FindHeavyAttackBarForPower(activeBarIndex, wantedPowerType)
    if not wantedPowerType then
        return nil
    end
    if activeBarIndex == BAR_WEREWOLF then
        return (wantedPowerType == POWERTYPE_STAMINA) and BAR_WEREWOLF or nil
    end
    if GetBarWeaponRestoreType(activeBarIndex) == wantedPowerType then
        return activeBarIndex
    end
    if not IsOakensoulBarLocked() then
        local otherBar = (activeBarIndex == BAR_PRIMARY) and BAR_BACKUP or BAR_PRIMARY
        if GetBarWeaponRestoreType(otherBar) == wantedPowerType then
            return otherBar
        end
    end
    return nil
end

local function RenderHeavyAttackHint(activeBarIndex, activeCat, haTargetBar, wantedPowerType, isHaBuildFiller)
    local ctrl = RotationsQueueControl
    if not ctrl then
        return
    end
    local ui = Rotations.sv.ui
    local targetBar = haTargetBar or activeBarIndex
    local targetCat = GetBarCategoryForIndex(targetBar) or activeCat
    local needBarSwap = (targetBar ~= activeBarIndex)

    local haIcon = FALLBACK_ICON
    if GetSlotTexture and targetCat then
        local ok, tex = pcall(GetSlotTexture, 2, targetCat)
        if ok and tex and not IsMissingIcon(tex) then
            haIcon = tex
        end
    end
    RotationsQueueControlAlert:SetTexture(haIcon)
    RotationsQueueControlKey:SetText(ui.showKeybind and HelixLang.L("BADGE_HA") or "")
    RotationsQueueControlKey:SetHidden(not ui.showKeybind)
    RotationsQueueControlBarSwap:SetAlpha((ui.showBarSwap and not IsOakensoulBarLocked() and activeBarIndex ~= BAR_WEREWOLF and needBarSwap) and 0.75 or 0)

    local procGlow = RotationsQueueControlProcGlow
    if procGlow then
        if isHaBuildFiller then
            procGlow:SetEdgeColor(0.25, 0.95, 1.0, 0.9)
            procGlow:SetHidden(not ui.showProcGlow)
        else
            procGlow:SetEdgeColor(1, 0.2, 0.2, 0.95)
            procGlow:SetHidden(false)
        end
    end
    local badge = RotationsQueueControlBadge
    if badge then
        if ui.showBadge then
            if isHaBuildFiller then
                badge:SetText(HelixLang.L("BADGE_HA"))
                badge:SetColor(0.45, 0.95, 1.0, 1)
            else
                local pTag = GetPowerTypeShortName(wantedPowerType)
                badge:SetText(pTag ~= "" and (HelixLang.L("BADGE_HA") .. " " .. pTag) or HelixLang.L("BADGE_RESS"))
                badge:SetColor(1, 0.35, 0.35, 1)
            end
            badge:SetHidden(false)
        else
            badge:SetHidden(true)
        end
    end
    ctrl:SetHidden(false)
end



-- Sammelt alle bereiten Ultimates (1 Icon oder 2 Icons BB/FB nebeneinander)
local function CollectReadyUltimates(activeBarIndex, settings)
    local results = {}
    if activeBarIndex == BAR_WEREWOLF then
        if not settings.ultiAllowWerewolfRevert then
            return results
        end
        local barCat = GetBarCategoryForIndex(BAR_WEREWOLF)
        if barCat then
            local ultId = ResolveSlotAbilityId(MAX_SLOT, barCat)
            if ultId and ultId > 0 then
                local ready, curUlt, reqUlt, rawCost = CanCastUltimate(ultId, BAR_WEREWOLF, MAX_SLOT, settings.ultiMinOverride or 0)
                if ready then
                    table.insert(results, { id = ultId, barIdx = BAR_WEREWOLF, currentUlt = curUlt, requiredUlt = reqUlt, cost = rawCost, label = HelixLang.L("BAR_LABEL_WW") })
                end
            end
        end
        return results
    end

    local mode = settings.ultiBarMode or "BOTH_SIDE_BY_SIDE"
    local minOverride = settings.ultiMinOverride or 0

    local function CheckBar(barIdx, label)
        local barCat = GetBarCategoryForIndex(barIdx)
        if not barCat then return nil end
        local ultId = ResolveSlotAbilityId(MAX_SLOT, barCat)
        if not ultId or ultId <= 0 then return nil end
        local ready, curUlt, reqUlt, rawCost = CanCastUltimate(ultId, barIdx, MAX_SLOT, minOverride)
        if ready then
            return { id = ultId, barIdx = barIdx, currentUlt = curUlt, requiredUlt = reqUlt, cost = rawCost, label = label }
        end
        return nil
    end

    -- Mit Eichenseelenring ist kein Bar-Wechsel möglich -> nur aktive Leiste überwachen
    if IsOakensoulBarLocked() then
        if mode == "FRONT" and activeBarIndex ~= BAR_PRIMARY then
            return results
        end
        if mode == "BACK" and activeBarIndex ~= BAR_BACKUP then
            return results
        end
        local activeLabel = (activeBarIndex == BAR_BACKUP) and HelixLang.L("BAR_LABEL_BACK") or HelixLang.L("BAR_LABEL_FRONT")
        local entry = CheckBar(activeBarIndex, activeLabel)
        if entry then
            table.insert(results, entry)
        end
        return results
    end

    if mode == "BOTH_SIDE_BY_SIDE" then
        local backUlt = CheckBar(BAR_BACKUP, HelixLang.L("BAR_LABEL_BACK"))
        local frontUlt = CheckBar(BAR_PRIMARY, HelixLang.L("BAR_LABEL_FRONT"))
        if backUlt and frontUlt then
            if backUlt.id == frontUlt.id then
                if activeBarIndex == BAR_BACKUP then
                    table.insert(results, backUlt)
                else
                    table.insert(results, frontUlt)
                end
            else
                -- Links Backbar (BB), rechts Frontbar (FB)
                table.insert(results, backUlt)
                table.insert(results, frontUlt)
            end
        elseif backUlt then
            table.insert(results, backUlt)
        elseif frontUlt then
            table.insert(results, frontUlt)
        end
        return results
    end

    local lblFront = HelixLang.L("BAR_LABEL_FRONT")
    local lblBack = HelixLang.L("BAR_LABEL_BACK")
    local order
    if mode == "FRONT" then
        order = { { BAR_PRIMARY, lblFront } }
    elseif mode == "BACK" then
        order = { { BAR_BACKUP, lblBack } }
    elseif mode == "ACTIVE" then
        order = { { activeBarIndex, (activeBarIndex == BAR_BACKUP) and lblBack or lblFront } }
    elseif mode == "AUTO_FRONT" then
        order = { { BAR_PRIMARY, lblFront }, { BAR_BACKUP, lblBack } }
    else
        order = { { BAR_BACKUP, lblBack }, { BAR_PRIMARY, lblFront } }
    end

    for _, pair in ipairs(order) do
        local entry = CheckBar(pair[1], pair[2])
        if entry then
            table.insert(results, entry)
            break
        end
    end
    return results
end

--[[ UNUSED (v2.6.6)
local function PickReadyUltimate(activeBarIndex, settings)
    local readyList = CollectReadyUltimates(activeBarIndex, settings)
    if #readyList > 0 then
        local first = readyList[1]
        return first.id, first.barIdx, first.currentUlt, first.requiredUlt
    end
    return nil, nil, 0, 0
end
--]]


local function HideAllUltiOverlays()
    if RotationsUltiControl then RotationsUltiControl:SetHidden(true) end
    if RotationsUltiControl2 then RotationsUltiControl2:SetHidden(true) end
end

local function RenderUltiControl(prefix, mainCtrl, offsetX, entry, activeBarIndex, ui, borderR, borderG, borderB)
    local uCtrl = _G[prefix]
    if not uCtrl or not entry then
        return
    end
    local ultiSize = ui.ultiSize or 58
    local ultiGap = ui.ultiGap or 10
    uCtrl:ClearAnchors()
    uCtrl:SetAnchor(BOTTOM, mainCtrl, TOP, offsetX, -ultiGap)
    uCtrl:SetDimensions(ultiSize, ultiSize)

    local onActiveBar = (entry.barIdx == activeBarIndex)
    local uAlert = _G[prefix .. "Alert"]
    if uAlert then
        uAlert:SetTexture(Rotations.GetAbilityDisplayIcon(entry.id))
    end
    local uKey = _G[prefix .. "Key"]
    if uKey then
        uKey:SetText(ui.showKeybind and (Rotations.SlotKeys[MAX_SLOT] or "") or "")
        uKey:SetHidden(not ui.showKeybind)
    end
    local uSwap = _G[prefix .. "BarSwap"]
    if uSwap then
        uSwap:SetAlpha((ui.showBarSwap and not IsOakensoulBarLocked() and activeBarIndex ~= BAR_WEREWOLF and not onActiveBar) and 0.75 or 0)
    end
    local uBorder = _G[prefix .. "Border"]
    if uBorder then
        uBorder:SetEdgeColor(borderR, borderG, borderB, 1)
        uBorder:SetHidden(not ui.ultiGlow)
    end
    local uBarLbl = _G[prefix .. "BarLabel"]
    if uBarLbl then
        if ui.ultiShowBarLabel and entry.label and entry.label ~= "" then
            uBarLbl:SetText(entry.label)
            uBarLbl:SetColor(borderR, borderG, borderB, 1)
            uBarLbl:SetHidden(false)
        else
            uBarLbl:SetHidden(true)
        end
    end
    local uInfo = _G[prefix .. "Info"]
    if uInfo then
        if ui.ultiShowCost then
            if ultiSize >= 54 and entry.requiredUlt and entry.requiredUlt > 0 then
                uInfo:SetText(string.format("%d/%d", entry.currentUlt, entry.requiredUlt))
            else
                uInfo:SetText(tostring(entry.currentUlt))
            end
            uInfo:SetHidden(false)
        else
            uInfo:SetHidden(true)
        end
    end
    uCtrl:SetHidden(false)
end

local function UpdateUltiOverlay(activeBarIndex, isEnemy, settings)
    local mainCtrl = RotationsQueueControl
    if not mainCtrl or not RotationsUltiControl then
        return
    end
    local ui = Rotations.sv.ui
    local displayMode = settings.ultiDisplayMode or "OVERLAY"
    if displayMode ~= "OVERLAY" and displayMode ~= "BOTH" then
        HideAllUltiOverlays()
        return
    end

    local vis = settings.ultiVisibility or "COMBAT_OR_TARGET"
    local shouldShow = false
    if vis == "ALWAYS" then
        shouldShow = true
    elseif vis == "TARGET_ONLY" then
        shouldShow = isEnemy
    else
        shouldShow = (isEnemy or Rotations.InCombat)
    end

    if not shouldShow then
        HideAllUltiOverlays()
        return
    end

    local readyList = CollectReadyUltimates(activeBarIndex, settings)
    if #readyList == 0 then
        HideAllUltiOverlays()
        return
    end

    if #readyList >= 2 and RotationsUltiControl2 then
        local left = readyList[1]
        local right = readyList[2]
        local ultiSize = ui.ultiSize or 58
        local sideGap = ui.ultiSideGap or 8
        local halfShift = (ultiSize + sideGap) / 2

        -- Teurere Ulti (z.B. Standarte 250) bekommt Goldrahmen, günstigere Türkis
        local leftCost = left.cost or 0
        local rightCost = right.cost or 0
        local leftBig = (leftCost > rightCost) or (leftCost == rightCost and left.barIdx == BAR_BACKUP)

        if leftBig then
            RenderUltiControl("RotationsUltiControl", mainCtrl, -halfShift, left, activeBarIndex, ui, 1, 0.78, 0.15)
            RenderUltiControl("RotationsUltiControl2", mainCtrl, halfShift, right, activeBarIndex, ui, 0.25, 0.95, 1)
        else
            RenderUltiControl("RotationsUltiControl", mainCtrl, -halfShift, left, activeBarIndex, ui, 0.25, 0.95, 1)
            RenderUltiControl("RotationsUltiControl2", mainCtrl, halfShift, right, activeBarIndex, ui, 1, 0.78, 0.15)
        end
    else
        RenderUltiControl("RotationsUltiControl", mainCtrl, 0, readyList[1], activeBarIndex, ui, 0.25, 0.95, 1)
        if RotationsUltiControl2 then
            RotationsUltiControl2:SetHidden(true)
        end
    end
end

-- Timer setzen & Opener-Schritt abhaken, wenn eine Fähigkeit genutzt wurde
function Rotations.OnActionSlotAbilityUsed(eventCode, slotNum)
    if slotNum == 1 then
        Rotations.MarkLightAttackWeaved()
        return
    end
    if not slotNum or slotNum < MIN_SLOT or slotNum > MAX_SLOT then
        return
    end
    local activeBarIndex, activeCat = GetActiveBarIndex()
    if not activeBarIndex then
        return
    end
    if activeBarIndex == BAR_WEREWOLF and slotNum == MAX_SLOT then
        return
    end

    local now = GetNowSeconds()
    Rotations.LastSlotPressTime = now
    Rotations.LastSlotPressNum = slotNum
    Rotations.LastSlotPressConfirmed = false

    local abilityId, meta = ResolveSlotAbilityId(slotNum, activeCat)
    if not abilityId or abilityId <= 0 or IsProcId(abilityId) then
        return
    end
    if meta and not Rotations.AbilityMeta[abilityId] then
        Rotations.AbilityMeta[abilityId] = meta
    end

    Rotations.OpenerDone[abilityId] = true
    Rotations.LastCastTime[abilityId] = now

    -- Skill wurde gedrückt -> für nächsten GCD wieder auf "LA fällig" zurücksetzen
    Rotations.LAWeavedThisGcd = false

    -- Kanalisierungsdauer erkennen (z.B. Strahlende Unterdrückung)
    Rotations.ChannelEndTime = 0
    if GetAbilityCastInfo and not (meta and meta.unresolvedCrafted) then
        local ok, channeled, castTimeMs, channelTimeMs = pcall(GetAbilityCastInfo, abilityId)
        if ok and channeled then
            local chMs = 0
            if type(channelTimeMs) == "number" and channelTimeMs > 0 then
                chMs = channelTimeMs
            elseif type(castTimeMs) == "number" and castTimeMs > 0 then
                chMs = castTimeMs
            end
            if chMs > 0 then
                Rotations.ChannelEndTime = now + (chMs / 1000)
            end
        end
    end

    if RotationsQueueControl and not RotationsQueueControl:IsHidden() and not (Rotations.sv.ui.unlocked or Rotations.testMode) then
        Rotations.UpdateLAReminder(activeCat, false)
    end

    local duration = GetTimerDurationForCast(abilityId, abilityId)
    if duration > 0 then
        SetSkillTimer(abilityId, now + duration, LowerText(Rotations.GetAbilityDisplayName(abilityId)))
    end
end

-- Hauptschleife (EVENT_MANAGER:RegisterForUpdate via SafeOnUpdate)
function Rotations.OnUpdate()
    local ctrl = RotationsQueueControl
    if not ctrl or not Rotations.sv then
        return
    end

    if not Rotations.IsCharacterEnabled() then
        ctrl:SetHidden(true)
        HideAllUltiOverlays()
        HideLAReminder()
        return
    end

    if Rotations.sv.ui.unlocked or Rotations.testMode then
        Rotations.ShowPreview()
        return
    end

    local activeBarIndex, activeCat = GetActiveBarIndex()
    if not activeBarIndex then
        ctrl:SetHidden(true)
        HideAllUltiOverlays()
        HideLAReminder()
        return
    end

    local profile = Rotations.GetCurrentProfile()
    local settings = profile.settings
    local isEnemy, hpPct = IsEnemyInReticle()

    -- Ulti-Overlay auch bei laufendem Kampf ohne Gegner im Fadenkreuz (je nach Einstellung)
    UpdateUltiOverlay(activeBarIndex, isEnemy, settings)

    if not isEnemy then
        ctrl:SetHidden(true)
        HideLAReminder()
        return
    end

    -- Zielwechsel auf frisches Ziel außerhalb des Kampfes -> Opener automatisch zurücksetzen (Dummy-Parses!)
    local targetName = GetUnitName("reticleover") or ""
    if not Rotations.InCombat and targetName ~= "" and targetName ~= Rotations.LastTargetKey and hpPct >= 0.99 then
        Rotations.OpenerDone = {}
    end
    Rotations.LastTargetKey = targetName

    local now = GetNowSeconds()
    local refreshBuffer = settings.refreshBuffer or 0.0
    local inlineUltiAllowed = (settings.ultiDisplayMode == "INLINE" or settings.ultiDisplayMode == "BOTH")

    local resources = GetPlayerResources()
    local weaponFirst = (settings.weaponPriorityFirst ~= false)
    local oakensoulLocked = IsOakensoulBarLocked()

    local displayAbilityId = -1
    local ownerAbilityId = -1
    local isProcHighlight = false
    local badgeText = nil
    local glowColor = nil
    local forceGlow = false
    local showHeavyAttack = false
    local haTargetBar = nil
    local haWantedPowerType = nil

    local function TryScheduleHeavyAttack(powerType)
        if showHeavyAttack or not settings.showHeavyAttackHint or not settings.useResourceCheck then
            return
        end
        local bar = FindHeavyAttackBarForPower(activeBarIndex, powerType)
        if bar then
            showHeavyAttack = true
            haTargetBar = bar
            haWantedPowerType = powerType
        end
    end

    -- Vorrangiger HA-Check bei <= haResourcePct% Magicka oder Stamina (nur wenn eine passende Regenerations-Waffe ausgerüstet ist):
    if settings.showHeavyAttackHint and settings.useResourceCheck then
        local haThresholdPct = (settings.haResourcePct or 15) / 100
        if haThresholdPct > 0 then
            if resources.magMax > 0 and resources.magPct <= haThresholdPct then
                TryScheduleHeavyAttack(POWERTYPE_MAGICKA)
            end
            if not showHeavyAttack and resources.stamMax > 0 and resources.stamPct <= haThresholdPct then
                TryScheduleHeavyAttack(POWERTYPE_STAMINA)
            end
        end
    end



    local function GetSkillSlotForCost(slots)
        if slots[activeBarIndex] then
            return activeBarIndex, slots[activeBarIndex]
        end
        if slots[BAR_PRIMARY] then
            return BAR_PRIMARY, slots[BAR_PRIMARY]
        end
        if slots[BAR_BACKUP] then
            return BAR_BACKUP, slots[BAR_BACKUP]
        end
        if slots[BAR_WEREWOLF] then
            return BAR_WEREWOLF, slots[BAR_WEREWOLF]
        end
        return activeBarIndex, nil
    end

    -- Buffs/Debuffs & Krux-Stacks nur einmal pro Tick sammeln
    local playerBuffs = CollectUnitBuffs("player")
    local targetDebuffs = CollectUnitBuffs("reticleover")
    local cruxStacks = GetCruxStacks(playerBuffs)

    -- 1. Opener-Sequenz (Start des Parses / Kampfes)
    if settings.useOpener then
        local bestOpenerId, bestOpenerOrder, bestOpenerPrio = -1, 9999, 9999
        for abilityId in pairs(Rotations.SlottedAbilities) do
            if IsSkillOnBarGroup(abilityId, activeBarIndex) and not Rotations.OpenerDone[abilityId] then
                local cfg = Rotations.EnsureSkillConfig(abilityId)
                local opOrder = cfg and cfg.openerOrder or 0
                if opOrder > 0 and cfg.type ~= "IGNORE" and not IsDroppedByHp(cfg, hpPct) then
                    local slots = Rotations.AbilitySlots[abilityId] or {}
                    local isUlt = (activeBarIndex == BAR_WEREWOLF and slots[BAR_WEREWOLF] == MAX_SLOT)
                        or (activeBarIndex ~= BAR_WEREWOLF and (oakensoulLocked and (slots[activeBarIndex] == MAX_SLOT) or (not oakensoulLocked and (slots[BAR_PRIMARY] == MAX_SLOT or slots[BAR_BACKUP] == MAX_SLOT))))
                    local usable = true
                    if isUlt then
                        if activeBarIndex == BAR_WEREWOLF and not settings.ultiAllowWerewolfRevert then
                            usable = false
                        else
                            local ultBar = slots[activeBarIndex] == MAX_SLOT and activeBarIndex or (slots[BAR_BACKUP] == MAX_SLOT and BAR_BACKUP or BAR_PRIMARY)
                            usable = CanCastUltimate(abilityId, ultBar, MAX_SLOT, settings.ultiMinOverride or 0)
                        end
                    elseif settings.useResourceCheck then
                        local costBar, costSlot = GetSkillSlotForCost(slots)
                        local affordable = EvaluateSkillResources(abilityId, cfg, costBar, costSlot, GetCachedLowerAbilityName(abilityId), resources, settings, now, false)
                        usable = affordable
                    end
                    if usable then
                        local slotOnActive = slots[activeBarIndex]
                        if (not isUlt) and settings.useRequirementCheck and slotOnActive and SafeHasRequirementFailure(slotOnActive, activeCat) then
                            usable = false
                        end
                    end
                    if usable then
                        local lNameOp = GetCachedLowerAbilityName(abilityId)
                        local _, cBlockedOp = EvaluateSkillCrux(cfg, cruxStacks)
                        local _, sBlockedOp = EvaluateSkillStacks(abilityId, lNameOp, cfg, playerBuffs, targetDebuffs, settings, now, refreshBuffer)
                        if cBlockedOp or sBlockedOp then
                            usable = false
                        end
                    end
                    if usable then
                        local prio = cfg.priority or 50
                        if opOrder < bestOpenerOrder or (opOrder == bestOpenerOrder and IsBetterCandidate(prio, abilityId, bestOpenerPrio, bestOpenerId)) then
                            bestOpenerId, bestOpenerOrder, bestOpenerPrio = abilityId, opOrder, prio
                        end
                    end
                end
            end
        end
        if bestOpenerId ~= -1 then
            displayAbilityId = bestOpenerId
            ownerAbilityId = bestOpenerId
            isProcHighlight = true
            badgeText = HelixLang.L("BADGE_OPENER", bestOpenerOrder)
        end
    end

    -- Aktuelle Peitschen-Stacks (Brodelnde Wut / Seething Fury) einmal sauber lesen
    local whipStacksRaw = 0
    if WHIP_GROUP then
        local wById = FindBestBuffByIds(playerBuffs, WHIP_GROUP.buffIds)
        if wById then
            whipStacksRaw = wById.stacks or 1
        --[[ UNUSED
        else
            local _, wStacks = FindBuffInfoAny(playerBuffs, WHIP_GROUP.buffFallbackNames, now)
            whipStacksRaw = wStacks or 0
        --]]
        end
    end

    -- Steinriesen-Ladungen (3 kostenlose Würfe) & Taumeln vorab einmal lesen
    local stoneChargeStacks, stoneStaggerStacks, stoneStaggerRem = 0, 0, 0
    if settings.useStoneGiantHelper and STONE_GROUP then
        local cById = FindBestBuffByIds(playerBuffs, STONE_GROUP.buffIds)
        if cById then
            stoneChargeStacks = cById.stacks or 1
        --[[ UNUSED
        else
            local _, cStacks = FindBuffInfoAny(playerBuffs, STONE_GROUP.buffFallbackNames, now)
            stoneChargeStacks = cStacks or 0
        --]]
        end
        local sById = FindBestBuffByIds(targetDebuffs, STONE_GROUP.debuffIds)
        if sById then
            stoneStaggerStacks = sById.stacks or 1
            stoneStaggerRem = (sById.endTime and sById.endTime > 0) and math.max(0, sById.endTime - now) or 999
        --[[ UNUSED
        else
            local _, sStacks, sRem = FindBuffInfoAny(targetDebuffs, STONE_GROUP.debuffFallbackNames, now)
            stoneStaggerStacks = sStacks or 0
            stoneStaggerRem = sRem or 0
        --]]
        end
    end

    -- 2. Eingebaute Procs & pro-Skill Krux-/Stack-/Proc-Regeln
    if displayAbilityId == -1 and activeBarIndex ~= BAR_WEREWOLF then
        if settings.useBuiltinProcs then
            -- Alle Fokus-Skills (Merciless Resolve, Relentless Focus, Grim Focus) mit individuellem Schwellenwert
            for abilityId in pairs(Rotations.SlottedAbilities) do
                if IsSkillOnBarGroup(abilityId, activeBarIndex) then
                    local lName = GetCachedLowerAbilityName(abilityId)
                    if IsFocusStackSkill(abilityId, lName) then
                        local cfg = Rotations.EnsureSkillConfig(abilityId)
                        local sMode = cfg and cfg.stackMode or "AUTO"
                        if cfg and cfg.type ~= "IGNORE" and sMode == "AUTO" and not IsDroppedByHp(cfg, hpPct) then
                            local _, cBlocked = EvaluateSkillCrux(cfg, cruxStacks)
                            local slotsFocus = Rotations.AbilitySlots[abilityId] or {}
                            local slotOnActiveFocus = slotsFocus[activeBarIndex]
                            local reqFailFocus = settings.useRequirementCheck and slotOnActiveFocus and SafeHasRequirementFailure(slotOnActiveFocus, activeCat)
                            if not cBlocked and not reqFailFocus then
                                local linkedRule = FindLinkedStackRule(abilityId, lName, cfg)
                                local mInfo, mStacks = FindSkillStackBuffInfo(abilityId, lName, cfg, "AT_LEAST", playerBuffs, targetDebuffs, now)
                                local req
                                if linkedRule and linkedRule.kind ~= "CRUX" and (not cfg.stackThreshold or cfg.stackThreshold <= 0) then
                                    req = math.max(1, math.floor((linkedRule.threshold or 1) + 0.5))
                                else
                                    req = GetEffectiveStackThreshold(abilityId, lName, cfg, settings)
                                end
                                if mInfo and mStacks >= req then
                                    displayAbilityId = IsFocusStackSkill(abilityId, lName) and ID_MERCILESS_PROC or abilityId
                                    ownerAbilityId = abilityId
                                    isProcHighlight = true
                                    badgeText = string.format("%d/%d", mStacks, req)
                                    break
                                end
                            end
                        end
                    end
                end
            end

            if displayAbilityId == -1 and CRYSTAL_GROUP and IsSkillOnBarGroup(ID_CRYSTAL_SHARDS, activeBarIndex) and FindBestBuffByIds(playerBuffs, CRYSTAL_GROUP.buffIds) then
                local cfg = Rotations.EnsureSkillConfig(ID_CRYSTAL_SHARDS)
                if cfg and cfg.type ~= "IGNORE" and (cfg.stackMode or "AUTO") ~= "DISABLED" and not IsDroppedByHp(cfg, hpPct) then
                    local _, cBlocked = EvaluateSkillCrux(cfg, cruxStacks)
                    if not cBlocked then
                        displayAbilityId = ID_CRYSTAL_PROC
                        ownerAbilityId = ID_CRYSTAL_SHARDS
                        isProcHighlight = true
                    end
                end
            end

            if displayAbilityId == -1 then
                for abilityId in pairs(Rotations.SlottedAbilities) do
                    local lName = GetCachedLowerAbilityName(abilityId)
                    if IsSkillOnBarGroup(abilityId, activeBarIndex) and IsMoltenWhipSkill(abilityId, lName) then
                        local cfg = Rotations.EnsureSkillConfig(abilityId)
                        if cfg and cfg.type ~= "IGNORE" and (cfg.stackMode or "AUTO") == "AUTO" and not IsDroppedByHp(cfg, hpPct) then
                            local reqWhip = GetEffectiveStackThreshold(abilityId, lName, cfg, settings)
                            if whipStacksRaw >= reqWhip then
                                local _, cBlocked = EvaluateSkillCrux(cfg, cruxStacks)
                                local slots = Rotations.AbilitySlots[abilityId] or {}
                                local costBar, costSlot = GetSkillSlotForCost(slots)
                                local affordable = (not cBlocked) and EvaluateSkillResources(abilityId, cfg, costBar, costSlot, lName, resources, settings, now, false)
                                if affordable then
                                    displayAbilityId = abilityId
                                    ownerAbilityId = abilityId
                                    isProcHighlight = true
                                    badgeText = string.format("%d/%d", whipStacksRaw, reqWhip)
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Pro-Skill Krux-, Stack- und eigene Buff-/Proc-Regeln (Mensch- UND Werwolf-Leiste)
    if displayAbilityId == -1 then
        local bestProcId, bestProcDisplayId, bestProcPrio, bestProcBadge, bestProcGlow = -1, -1, 9999, nil, nil
        for abilityId in pairs(Rotations.SlottedAbilities) do
            if IsSkillOnBarGroup(abilityId, activeBarIndex) then
                local cfg = Rotations.EnsureSkillConfig(abilityId)
                if cfg and cfg.type ~= "IGNORE" and not IsDroppedByHp(cfg, hpPct) then
                    local lName = GetCachedLowerAbilityName(abilityId)
                    local cTrig, cBlocked, cBadge = EvaluateSkillCrux(cfg, cruxStacks)
                    local sTrig, sBlocked, sBadge, sProcImm = EvaluateSkillStacks(abilityId, lName, cfg, playerBuffs, targetDebuffs, settings, now, refreshBuffer)

                    if not cBlocked and not sBlocked then
                        local triggered, pBadge, pGlow = false, nil, nil
                        if cTrig and (cfg.cruxMode == "AT_LEAST" or cfg.type == "PROC") then
                            triggered, pBadge, pGlow = true, cBadge, { 0.15, 0.95, 0.55, 0.95 }
                        elseif sTrig and sProcImm then
                            triggered, pBadge, pGlow = true, sBadge, nil
                        elseif cfg.procMode and cfg.procMode ~= "NONE" then
                            local customTrig, customBadge = EvaluateCustomProc(cfg, playerBuffs, targetDebuffs, now, refreshBuffer)
                            if customTrig then
                                triggered, pBadge, pGlow = true, customBadge, nil
                            end
                        end

                        if triggered then
                            local slots = Rotations.AbilitySlots[abilityId] or {}
                            local costBar, costSlot = GetSkillSlotForCost(slots)
                            local affordable = EvaluateSkillResources(abilityId, cfg, costBar, costSlot, lName, resources, settings, now, false)
                            local slotOnActiveProc = slots[activeBarIndex]
                            local reqFailProc = settings.useRequirementCheck and slotOnActiveProc and SafeHasRequirementFailure(slotOnActiveProc, activeCat)
                            if affordable and not reqFailProc then
                                local prio = cfg.priority or 50
                                local lrPrio = FindLinkedStackRule(abilityId, lName, cfg)
                                if lrPrio and type(lrPrio.procPriority) == "number" and lrPrio.procPriority > 0 then
                                    prio = math.min(prio, lrPrio.procPriority)
                                end
                                if IsBetterCandidate(prio, abilityId, bestProcPrio, bestProcId) then
                                    local effStackMode = cfg.stackMode or "AUTO"
                                    if effStackMode == "AUTO" then
                                        local lr = FindLinkedStackRule(abilityId, lName, cfg)
                                        if lr and lr.kind ~= "CRUX" and lr.target ~= "reticleover" and lr.operator ~= "<" then
                                            effStackMode = "AT_LEAST"
                                        end
                                    end
                                    local dispId = (IsFocusStackSkill(abilityId, lName) and effStackMode == "AT_LEAST" and sTrig and sProcImm) and ID_MERCILESS_PROC or abilityId
                                    bestProcId, bestProcDisplayId, bestProcPrio, bestProcBadge, bestProcGlow = abilityId, dispId, prio, pBadge, pGlow
                                end
                            end
                        end
                    end
                end
            end
        end
        if bestProcId ~= -1 then
            displayAbilityId = bestProcDisplayId
            ownerAbilityId = bestProcId
            isProcHighlight = true
            badgeText = bestProcBadge
            glowColor = bestProcGlow
        end
    end

     -- 3. Reguläre Prioritätenliste: HEAL -> DOT -> EXEC -> SPAM
    --    Pass 1 (healthy): Waffen-Tier -> Klassen-Tier, gesunde Ressourcen, ohne gedrosselte Krallen
    --    Pass 2 (low):     Bezahlbarer Fallback unterhalb Reserve-Schwelle (oranger Rahmen + LOW)
    --    Pass 3 (empty):   Heavy-Attack-Hinweis (roter Rahmen + HA / RESS)
    if displayAbilityId == -1 then
        Rotations._buckets = Rotations._buckets or { healthy = {}, lowRes = {}, softSkip = {} }
        local function ResetBucket(b)
            b.healId, b.healTier, b.healPrio = -1, 99, 9999
            b.dotId, b.dotTier, b.dotPrio, b.dotProc, b.dotBadge, b.dotGlow = -1, 99, 9999, false, nil, nil
            b.execId, b.execTier, b.execPrio, b.execProc, b.execBadge, b.execGlow = -1, 99, 9999, false, nil, nil
            b.spamId, b.spamTier, b.spamPrio, b.spamProc, b.spamBadge, b.spamGlow = -1, 99, 9999, false, nil, nil
            return b
        end

        local healthy = ResetBucket(Rotations._buckets.healthy)
        local lowRes = ResetBucket(Rotations._buckets.lowRes)
        local softSkip = ResetBucket(Rotations._buckets.softSkip)
 --       local sawUnaffordable = false  -- UNUSED

        local function ConsiderBucket(bucket, skillType, tier, prio, abilityId, procFlag, pBadge, pGlow)
            if skillType == "HEALING" then
                if IsBetterTierCandidate(tier, prio, abilityId, bucket.healTier, bucket.healPrio, bucket.healId) then
                    bucket.healId, bucket.healTier, bucket.healPrio = abilityId, tier, prio
                end
            elseif skillType == "DOT" then
                if IsBetterTierCandidate(tier, prio, abilityId, bucket.dotTier, bucket.dotPrio, bucket.dotId) then
                    bucket.dotId, bucket.dotTier, bucket.dotPrio, bucket.dotProc, bucket.dotBadge, bucket.dotGlow = abilityId, tier, prio, procFlag, pBadge, pGlow
                end
            elseif skillType == "EXEC" then
                if IsBetterTierCandidate(tier, prio, abilityId, bucket.execTier, bucket.execPrio, bucket.execId) then
                    bucket.execId, bucket.execTier, bucket.execPrio, bucket.execProc, bucket.execBadge, bucket.execGlow = abilityId, tier, prio, procFlag, pBadge, pGlow
                end
            elseif skillType == "SPAM" then
                if IsBetterTierCandidate(tier, prio, abilityId, bucket.spamTier, bucket.spamPrio, bucket.spamId) then
                    bucket.spamId, bucket.spamTier, bucket.spamPrio, bucket.spamProc, bucket.spamBadge, bucket.spamGlow = abilityId, tier, prio, procFlag, pBadge, pGlow
                end
            end
        end

        for abilityId in pairs(Rotations.SlottedAbilities) do
            if IsSkillOnBarGroup(abilityId, activeBarIndex) then
                local cfg = Rotations.EnsureSkillConfig(abilityId)
                if cfg and cfg.type ~= "IGNORE" and cfg.type ~= "PROC" and not cfg.procOnly and not IsDroppedByHp(cfg, hpPct) then
                    local slots = Rotations.AbilitySlots[abilityId] or {}
                    local isUlt = (activeBarIndex == BAR_WEREWOLF and slots[BAR_WEREWOLF] == MAX_SLOT)
                        or (activeBarIndex ~= BAR_WEREWOLF and (oakensoulLocked and (slots[activeBarIndex] == MAX_SLOT) or (not oakensoulLocked and (slots[BAR_PRIMARY] == MAX_SLOT or slots[BAR_BACKUP] == MAX_SLOT))))
                    local lName = GetCachedLowerAbilityName(abilityId)

                     -- Kompakter Sperr-Check (ohne GCD-Falle):
                    local slotOnActive = slots[activeBarIndex]
                    local toggledOn = (slotOnActive and SafeIsSlotToggled(slotOnActive, activeCat))
                    local slotBlocked = (not isUlt) and IsSkillSlotLockedOrInUse(slots, activeBarIndex, activeCat)
                    local reqFailed = (not isUlt) and settings.useRequirementCheck and slotOnActive and SafeHasRequirementFailure(slotOnActive, activeCat)
					local summonActiveOnPlayer = false
					if (not isUlt) and lName ~= "" and not IsStoneGiantSkill(lName, abilityId) and playerBuffs and playerBuffs.byName and playerBuffs.byName[lName] then
						local bEnd = playerBuffs.byName[lName].endTime or 0
						if bEnd > (now + refreshBuffer - 0.15) then     -- extra wartezeit 150 ms um nicht castbare skill abzufangen
							summonActiveOnPlayer = true
						end
					end

                    if reqFailed and not isUlt then
                        local costBarReq, costSlotReq = GetSkillSlotForCost(slots)
                        local affReq = EvaluateSkillResources(abilityId, cfg, costBarReq, costSlotReq, lName, resources, settings, now, false)
                        if not affReq then
                        --    sawUnaffordable = true
                            local _, pTypeReq = GetEffectiveSkillCost(abilityId, costBarReq, costSlotReq)
                            TryScheduleHeavyAttack(pTypeReq)
                        end
                    end

                    local usable = (not toggledOn) and (not slotBlocked) and (not reqFailed) and (not summonActiveOnPlayer)



                    if isUlt then
                        if not inlineUltiAllowed or (activeBarIndex == BAR_WEREWOLF and not settings.ultiAllowWerewolfRevert) then
                            usable = false
                        else
                            local ultBar = (slots[activeBarIndex] == MAX_SLOT) and activeBarIndex or (slots[BAR_BACKUP] == MAX_SLOT and BAR_BACKUP or BAR_PRIMARY)
                            usable = CanCastUltimate(abilityId, ultBar, MAX_SLOT, settings.ultiMinOverride or 0)
                        end
                    end

                    -- Pro-Skill Krux- & Stack-Sperre (cruxOnly / stackOnly)
                    local cTrig, cBlocked, cBadge = false, false, nil
                    local sTrig, sBlocked, sBadge = false, false, nil
                    if usable then
                        cTrig, cBlocked, cBadge = EvaluateSkillCrux(cfg, cruxStacks)
                        sTrig, sBlocked, sBadge = EvaluateSkillStacks(abilityId, lName, cfg, playerBuffs, targetDebuffs, settings, now, refreshBuffer)
                        if cBlocked or sBlocked then
                            usable = false
                        end
                    end

                    -- Peitsche-Schutz: nur im AUTO-Modus aktiv, solange Peitsche nicht voll geladen ist
                    if usable and settings.whipOnlyAtFullStacks and IsMoltenWhipSkill(abilityId, lName) and (cfg.stackMode or "AUTO") == "AUTO" then
                        local reqWhip = GetEffectiveStackThreshold(abilityId, lName, cfg, settings)
                        if whipStacksRaw < reqWhip then
                            usable = false
                        end
                    end

                    if usable then
                        local isStone = settings.useStoneGiantHelper and IsStoneGiantSkill(lName, abilityId) and (cfg.stackMode or "AUTO") == "AUTO"
                        local isFreeCharge = (isStone and stoneChargeStacks > 0)
                        local affordable, isHealthy, isSoftSkipped = true, true, false
                        local costBar, costSlot = nil, nil
                        if not isUlt then
                            costBar, costSlot = GetSkillSlotForCost(slots)
                            affordable, isHealthy, isSoftSkipped = EvaluateSkillResources(abilityId, cfg, costBar, costSlot, lName, resources, settings, now, isFreeCharge)
                        end

                        if not affordable then
                           --  sawUnaffordable = true
                            local _, pTypeAff = GetEffectiveSkillCost(abilityId, costBar, costSlot)
                            TryScheduleHeavyAttack(pTypeAff)
                        else

                            local baseTier = (weaponFirst and activeBarIndex ~= BAR_WEREWOLF and IsWeaponPriorityTier(abilityId, lName)) and 0 or 1
                            local prio = cfg.priority or 50
                            local eligible = false
                            local candProc, candBadge, candGlow = false, nil, nil
                            local effTier, effPrio = baseTier, prio

                            if cfg.type == "DOT" then
                                local expiresAt = GetSkillTimer(abilityId)
                                local debuffInfo = targetDebuffs and targetDebuffs.byId and targetDebuffs.byId[abilityId]
                                if not debuffInfo and targetDebuffs and targetDebuffs.byName and lName ~= "" then
                                    debuffInfo = targetDebuffs.byName[lName]
                                end
                                if debuffInfo and debuffInfo.endTime and debuffInfo.endTime > expiresAt then
                                    expiresAt = debuffInfo.endTime
                                    SetSkillTimer(abilityId, expiresAt, lName)
                                end
                                if (expiresAt - refreshBuffer) <= now then
                                    eligible = true
                                end
                            elseif cfg.type == "HEALING" then
                                local skillHealThreshold = GetEffectiveHealThreshold(cfg, settings)
                                local expiresAt = GetSkillTimer(abilityId)
                                if resources.hpPct <= skillHealThreshold and expiresAt <= now then
                                    eligible = true
                                end
                            elseif cfg.type == "EXEC" then
                                local skillExecThreshold = GetEffectiveExecThreshold(abilityId, cfg, settings)
                                if hpPct <= skillExecThreshold then
                                    eligible = true
                                end
                            elseif cfg.type == "SPAM" and not settings.haBuildMode then
                                eligible = true
                                if isStone then
                                    local reqStagger = (cfg.stackThreshold and cfg.stackThreshold > 0)
                                        and math.floor(cfg.stackThreshold + 0.5)
                                        or (settings.stoneGiantTargetStacks or 3)
                                    if stoneChargeStacks > 0 then
                                        effTier = 0
                                        effPrio = math.min(effPrio, 10)
                                        candProc = true
                                        candBadge = tostring(stoneChargeStacks)
                                    elseif stoneStaggerStacks < reqStagger or (stoneStaggerRem > 0 and stoneStaggerRem <= (refreshBuffer + 1.5)) then
                                        effPrio = math.min(effPrio, 15)
                                        candProc = true
                                        candBadge = tostring(stoneStaggerStacks) .. "/" .. tostring(reqStagger)
                                    end
                                end
                            end

                            if eligible then
                                if cTrig then
                                    if cfg.type == "SPAM" and cfg.cruxMode == "BELOW" then
                                        effPrio = math.min(effPrio, 15)
                                    end
                                    candProc = true
                                    candBadge = cBadge
                                    candGlow = { 0.15, 0.95, 0.55, 0.95 }
                                elseif sTrig then
                                    if cfg.type == "SPAM" and (cfg.stackMode == "BELOW" or cfg.stackMode == "TARGET_BELOW") then
                                        effPrio = math.min(effPrio, 15)
                                    end
                                    candProc = true
                                    candBadge = sBadge
                                end

                                if isSoftSkipped then
                                    ConsiderBucket(softSkip, cfg.type, effTier, effPrio, abilityId, candProc, candBadge, candGlow)
                                elseif isHealthy then
                                    ConsiderBucket(healthy, cfg.type, effTier, effPrio, abilityId, candProc, candBadge, candGlow)
                                else
                                    ConsiderBucket(lowRes, cfg.type, effTier, effPrio, abilityId, candProc, candBadge, candGlow)
                                end
                            end
                        end
                    end
                end
            end
        end

        local healBadge = HelixLang.L("BADGE_HEAL")
        local function PickFromBucket(bucket)
            if bucket.healId ~= -1 then
                return bucket.healId, true, healBadge, { 0.2, 0.95, 0.4, 0.95 }
            elseif bucket.dotId ~= -1 then
                return bucket.dotId, bucket.dotProc, bucket.dotBadge, bucket.dotGlow
            elseif bucket.execId ~= -1 then
                return bucket.execId, bucket.execProc, bucket.execBadge, bucket.execGlow
            elseif bucket.spamId ~= -1 then
                return bucket.spamId, bucket.spamProc, bucket.spamBadge, bucket.spamGlow
            end
            return -1, false, nil, nil
        end

        local pickId, pickProc, pickBadge, pickGlow = PickFromBucket(healthy)
        if pickId ~= -1 then
            displayAbilityId, ownerAbilityId = pickId, pickId
            isProcHighlight, badgeText, glowColor = pickProc, pickBadge, pickGlow
            if pickBadge == healBadge then
                forceGlow = true
                glowColor = { 0.2, 0.95, 0.4, 0.95 }
            end
        else
            local lowId = PickFromBucket(lowRes)
            if lowId ~= -1 then
                displayAbilityId, ownerAbilityId = lowId, lowId
                isProcHighlight = true
                forceGlow = true
                glowColor = { 1, 0.45, 0.05, 0.95 }
                badgeText = HelixLang.L("BADGE_LOW")
            else
                local softId, softProc, softBadge, softGlow = PickFromBucket(softSkip)
                if softId ~= -1 then
                    displayAbilityId, ownerAbilityId = softId, softId
                    isProcHighlight, badgeText, glowColor = softProc, softBadge, softGlow
                end
            end
        end
    end

    if showHeavyAttack and haTargetBar then
        RenderHeavyAttackHint(activeBarIndex, activeCat, haTargetBar, haWantedPowerType, false)
        HideLAReminder()

    elseif displayAbilityId ~= -1 then
        RenderRecommendation(displayAbilityId, ownerAbilityId, activeBarIndex, isProcHighlight, badgeText, glowColor, forceGlow)
        if settings.haBuildMode then
            HideLAReminder()
        else
            Rotations.UpdateLAReminder(activeCat, false)
        end
    elseif settings.haBuildMode then
        RenderHeavyAttackHint(activeBarIndex, activeCat, activeBarIndex, nil, true)
        HideLAReminder()
    else
        ctrl:SetHidden(true)
        HideLAReminder()
    end

end

-- UI / Fenster-Verwaltung (inkl. Ulti-Overlay & LA-Weaving-Erinnerung)
function Rotations.ApplyUI()
    local ctrl = RotationsQueueControl
    if not ctrl or not Rotations.sv or not Rotations.sv.ui then
        return
    end

    local ui = Rotations.sv.ui
    local size = ui.iconSize or 75

    ctrl:ClearAnchors()
    ctrl:SetAnchor(ui.point or CENTER, GuiRoot, ui.relPoint or CENTER, ui.offsetX or 0, ui.offsetY or 150)
    ctrl:SetDimensions(size, size)

    local unlocked = ui.unlocked == true
    ctrl:SetMovable(unlocked)
    ctrl:SetMouseEnabled(unlocked)

    local border = RotationsQueueControlBorder
    if border then
        border:SetEdgeColor(1, 0.84, 0, 1)
        border:SetCenterColor(0, 0, 0, 0.35)
        border:SetHidden(not unlocked)
    end

    local procGlow = RotationsQueueControlProcGlow
    if procGlow then
        procGlow:SetEdgeColor(1, 0.72, 0.1, 0.95)
        procGlow:SetCenterColor(0, 0, 0, 0)
        procGlow:SetHidden(true)
    end

    local keyLabel = RotationsQueueControlKey
    if keyLabel then
        local fontSize = math.max(16, math.floor(size * 0.38))
        keyLabel:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", fontSize))
        keyLabel:SetColor(1, 1, 1, 1)
        keyLabel:SetHidden(not ui.showKeybind)
    end

    local badgeLabel = RotationsQueueControlBadge
    if badgeLabel then
        local bFont = math.max(12, math.floor(size * 0.21))
        badgeLabel:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", bFont))
        badgeLabel:SetColor(1, 0.9, 0.35, 1)
        badgeLabel:SetHidden(true)
    end

    local barSwap = RotationsQueueControlBarSwap
    if barSwap and not ui.showBarSwap then
        barSwap:SetAlpha(0)
    end

    -- Beide Ulti-Overlays über dem Haupt-Icon konfigurieren
    local function StyleUltiControl(prefix, offsetX)
        local uCtrl = _G[prefix]
        if not uCtrl then
            return nil
        end
        local ultiSize = ui.ultiSize or 58
        local ultiGap = ui.ultiGap or 10
        uCtrl:ClearAnchors()
        uCtrl:SetAnchor(BOTTOM, ctrl, TOP, offsetX, -ultiGap)
        uCtrl:SetDimensions(ultiSize, ultiSize)

        local uBorder = _G[prefix .. "Border"]
        if uBorder then
            uBorder:SetEdgeColor(0.25, 0.95, 1, 1)
            uBorder:SetCenterColor(0, 0, 0, 0.25)
            uBorder:SetHidden(true)
        end

        local uKey = _G[prefix .. "Key"]
        if uKey then
            local uFont = math.max(14, math.floor(ultiSize * 0.36))
            uKey:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", uFont))
            uKey:SetColor(1, 1, 1, 1)
            uKey:SetHidden(not ui.showKeybind)
        end

        local uBarLbl = _G[prefix .. "BarLabel"]
        if uBarLbl then
            local blFont = math.max(10, math.floor(ultiSize * 0.20))
            uBarLbl:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", blFont))
            uBarLbl:SetColor(1, 0.9, 0.45, 1)
            uBarLbl:SetHidden(true)
        end

        local uInfo = _G[prefix .. "Info"]
        if uInfo then
            local iFont = math.max(10, math.floor(ultiSize * 0.20))
            uInfo:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", iFont))
            uInfo:SetColor(0.85, 1, 1, 1)
            uInfo:SetHidden(true)
        end

        local uSwap = _G[prefix .. "BarSwap"]
        if uSwap and not ui.showBarSwap then
            uSwap:SetAlpha(0)
        end
        return uCtrl
    end

    local ultiCtrl = StyleUltiControl("RotationsUltiControl", 0)
    local ultiCtrl2 = StyleUltiControl("RotationsUltiControl2", ((ui.ultiSize or 58) + (ui.ultiSideGap or 8)) / 2)
    Rotations.ApplyLAReminderLayout()

    if not Rotations.IsCharacterEnabled() then
        ctrl:SetHidden(true)
        if ultiCtrl then ultiCtrl:SetHidden(true) end
        if ultiCtrl2 then ultiCtrl2:SetHidden(true) end
        HideLAReminder()
        return
    end

    if unlocked or Rotations.testMode then
        Rotations.ShowPreview()
    else
        ctrl:SetHidden(true)
        if ultiCtrl then ultiCtrl:SetHidden(true) end
        if ultiCtrl2 then ultiCtrl2:SetHidden(true) end
        HideLAReminder()
    end
    if Rotations.RegisterUpdateLoop then
        Rotations.RegisterUpdateLoop()
    end
end


function Rotations.OnMoveStop(control)
    if not control or not Rotations.sv or not Rotations.sv.ui then
        return
    end
    local isValidAnchor, point, _, relPoint, offsetX, offsetY = control:GetAnchor(0)
    if isValidAnchor then
        Rotations.sv.ui.point = point
        Rotations.sv.ui.relPoint = relPoint
        Rotations.sv.ui.offsetX = math.floor(offsetX + 0.5)
        Rotations.sv.ui.offsetY = math.floor(offsetY + 0.5)
    end
end

function Rotations.ShowPreview()
    local ctrl = RotationsQueueControl
    if not ctrl or not Rotations.sv or not Rotations.sv.ui then
        return
    end

    local ui = Rotations.sv.ui
    local previewAbilityId = nil
    for abilityId in pairs(Rotations.SlottedAbilities) do
        local slots = Rotations.AbilitySlots[abilityId]
        if slots and (slots[BAR_PRIMARY] and slots[BAR_PRIMARY] < MAX_SLOT or slots[BAR_BACKUP] and slots[BAR_BACKUP] < MAX_SLOT) then
            previewAbilityId = abilityId
            break
        end
    end
    if not previewAbilityId then
        previewAbilityId = next(Rotations.SlottedAbilities)
    end

    local iconPath = previewAbilityId and Rotations.GetAbilityDisplayIcon(previewAbilityId) or FALLBACK_ICON
    local keyText = "1"
    if previewAbilityId then
        local slots = Rotations.AbilitySlots[previewAbilityId]
        local slot = slots and (slots[BAR_PRIMARY] or slots[BAR_BACKUP] or slots[BAR_WEREWOLF])
        if slot then
            keyText = Rotations.SlotKeys[slot] or ""
        end
    end

    RotationsQueueControlAlert:SetTexture(iconPath)
    RotationsQueueControlKey:SetText(ui.showKeybind and keyText or "")
    RotationsQueueControlKey:SetHidden(not ui.showKeybind)
    local oakensoulLocked = IsOakensoulBarLocked()
    RotationsQueueControlBarSwap:SetAlpha((ui.showBarSwap and not oakensoulLocked) and 0.45 or 0)
    if RotationsQueueControlProcGlow then
        RotationsQueueControlProcGlow:SetHidden(true)
    end
    if RotationsQueueControlBadge then
        RotationsQueueControlBadge:SetText(HelixLang.L("BADGE_OPENER", 1))
        RotationsQueueControlBadge:SetHidden(not ui.showBadge)
    end
    ctrl:SetHidden(false)

    -- Ulti-Vorschau im Test-/Entsperren-Modus (1 oder 2 Icons nebeneinander)
    local ultiCtrl = RotationsUltiControl
    local ultiCtrl2 = RotationsUltiControl2
    local settings = Rotations.GetCurrentProfile().settings
    local showUltiPreview = (settings.ultiDisplayMode == "OVERLAY" or settings.ultiDisplayMode == "BOTH")
    if ultiCtrl then
        if showUltiPreview then
            local ultBackId, ultFrontId = nil, nil
            for abilityId in pairs(Rotations.SlottedAbilities) do
                local slots = Rotations.AbilitySlots[abilityId]
                if slots then
                    if slots[BAR_BACKUP] == MAX_SLOT then ultBackId = abilityId end
                    if slots[BAR_PRIMARY] == MAX_SLOT then ultFrontId = abilityId end
                end
            end
            local ultiSize = ui.ultiSize or 58
            local ultiGap = ui.ultiGap or 10
            local sideGap = ui.ultiSideGap or 8
            local keyStr = ui.showKeybind and (Rotations.SlotKeys[MAX_SLOT] or "R") or ""
            local lblBack = HelixLang.L("BAR_LABEL_BACK")
            local lblFront = HelixLang.L("BAR_LABEL_FRONT")
            local lblUlt = string.upper(HelixLang.L("POWER_ULT"))

            local function FillPreviewUlti(prefix, offsetX, iconId, barText, infoText, borderR, borderG, borderB, showSwap)
                local uCtrl = _G[prefix]
                if not uCtrl then return end
                uCtrl:ClearAnchors()
                uCtrl:SetAnchor(BOTTOM, ctrl, TOP, offsetX, -ultiGap)
                uCtrl:SetDimensions(ultiSize, ultiSize)
                local uAlert = _G[prefix .. "Alert"]
                if uAlert then
                    uAlert:SetTexture(iconId and Rotations.GetAbilityDisplayIcon(iconId) or FALLBACK_ICON)
                end
                local uKey = _G[prefix .. "Key"]
                if uKey then
                    uKey:SetText(keyStr)
                    uKey:SetHidden(not ui.showKeybind)
                end
                local uSwap = _G[prefix .. "BarSwap"]
                if uSwap then
                    uSwap:SetAlpha((ui.showBarSwap and showSwap) and 0.45 or 0)
                end
                local uBorder = _G[prefix .. "Border"]
                if uBorder then
                    uBorder:SetEdgeColor(borderR, borderG, borderB, 1)
                    uBorder:SetHidden(not ui.ultiGlow)
                end
                local uBarLbl = _G[prefix .. "BarLabel"]
                if uBarLbl then
                    uBarLbl:SetText(barText or "")
                    uBarLbl:SetColor(borderR, borderG, borderB, 1)
                    uBarLbl:SetHidden(not (ui.ultiShowBarLabel and barText and barText ~= ""))
                end
                local uInfo = _G[prefix .. "Info"]
                if uInfo then
                    uInfo:SetText(infoText or "")
                    uInfo:SetHidden(not ui.ultiShowCost)
                end
                uCtrl:SetHidden(false)
            end

            if oakensoulLocked then
                local activeBarIdx = GetActiveBarIndex()
                local singleId = (activeBarIdx == BAR_BACKUP) and (ultBackId or ultFrontId) or (ultFrontId or ultBackId)
                local singleLbl = (activeBarIdx == BAR_BACKUP) and lblBack or lblFront
                FillPreviewUlti("RotationsUltiControl", 0, singleId, singleLbl, lblUlt, 0.25, 0.95, 1, false)
                if ultiCtrl2 then ultiCtrl2:SetHidden(true) end
            elseif settings.ultiBarMode == "BOTH_SIDE_BY_SIDE" then
                local halfShift = (ultiSize + sideGap) / 2
                local infoBB = (ultiSize >= 54) and "265/250" or "250"
                local infoFB = (ultiSize >= 54) and "265/125" or "125"
                FillPreviewUlti("RotationsUltiControl", -halfShift, ultBackId or ultFrontId, lblBack, infoBB, 1, 0.78, 0.15, true)
                FillPreviewUlti("RotationsUltiControl2", halfShift, ultFrontId or ultBackId, lblFront, infoFB, 0.25, 0.95, 1, false)
            else
                local singleId = (settings.ultiBarMode == "BACK" or settings.ultiBarMode == "AUTO_BACK") and (ultBackId or ultFrontId) or (ultFrontId or ultBackId)
                local singleLbl = (singleId == ultBackId and ultBackId ~= nil) and lblBack or lblFront
                FillPreviewUlti("RotationsUltiControl", 0, singleId, singleLbl, lblUlt, 0.25, 0.95, 1, false)
                if ultiCtrl2 then ultiCtrl2:SetHidden(true) end
            end
        else
            ultiCtrl:SetHidden(true)
            if ultiCtrl2 then ultiCtrl2:SetHidden(true) end
        end
    end

    local _, previewCat = GetActiveBarIndex()
    Rotations.ApplyLAReminderLayout()
    Rotations.UpdateLAReminder(previewCat, true)
end

local function SafeOnUpdate()
    if not Rotations or not Rotations.OnUpdate then
        return
    end
    local ok, err = pcall(Rotations.OnUpdate)
    if not ok and err then
        local now = GetNowSeconds()
        if not Rotations._lastUpdateErrTime or Rotations._lastUpdateErrTime <= 0 or (now - Rotations._lastUpdateErrTime) >= 5 then
            Rotations._lastUpdateErrTime = now
            local prefix = (HelixLang and HelixLang.L and HelixLang.L("PREFIX")) or "[Helix Rotations] "
            d(prefix .. "OnUpdate-Fehler: " .. tostring(err))
        end
    end
end

function Rotations.GetTargetUpdateIntervalMs()
    local ui = (Rotations.sv and Rotations.sv.ui) or {}
    local soloMs = math.max(50, math.min(500, ui.updateIntervalMs or 100))
    local oocMs = math.max(100, math.min(1000, ui.updateIntervalOocMs or 500))
    local groupMs = math.max(50, math.min(500, ui.updateIntervalGroupMs or 180))

    if Rotations.testMode or (ui.unlocked == true) then
        return soloMs
    end

    if not Rotations.InCombat then
        return oocMs
    end

    local rawSize = (GetGroupSize and GetGroupSize()) or 0
    local playerCount = 0
    if rawSize > 0 then
        for i = 1, rawSize do
            local tag = GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist and DoesUnitExist(tag) then
                local isComp = (IsUnitCompanion and IsUnitCompanion(tag))
                    or (GetUnitType and UNIT_TYPE_COMPANION ~= nil and GetUnitType(tag) == UNIT_TYPE_COMPANION)
                if not isComp then
                    playerCount = playerCount + 1
                end
            end
        end
    end

    if playerCount > 2 then
        return groupMs
    end
    return soloMs
end

function Rotations.RegisterUpdateLoop()
    local interval = Rotations.GetTargetUpdateIntervalMs()
    if Rotations._activeUpdateIntervalMs == interval then
        return
    end
    Rotations._activeUpdateIntervalMs = interval
    EVENT_MANAGER:UnregisterForUpdate(Rotations.updateEventName)
    EVENT_MANAGER:RegisterForUpdate(Rotations.updateEventName, interval, SafeOnUpdate)
end


-- === ENDE TEIL 1 ===
-- Rotations.lua (Helix Rotations - TEIL 2A)
-- Direkt nach "-- === ENDE TEIL 1 ===" einfügen.

-- Ingame-Menü (LibAddonMenu-2.0) & Tooltips
local function FormatBarAndSlot(abilityId)
    local bars = Rotations.AbilityBars[abilityId] or {}
    local slots = Rotations.AbilitySlots[abilityId] or {}
    local meta = Rotations.AbilityMeta[abilityId]
    local isUlt = (slots[BAR_PRIMARY] == MAX_SLOT or slots[BAR_BACKUP] == MAX_SLOT or slots[BAR_WEREWOLF] == MAX_SLOT)
    local suffix = isUlt and " [Ult]" or ""

    if bars[BAR_PRIMARY] and bars[BAR_BACKUP] then
        return HelixLang.L("SKILL_LOC_BOTH", slots[BAR_PRIMARY], slots[BAR_BACKUP], suffix)
    elseif bars[BAR_PRIMARY] then
        return HelixLang.L("SKILL_LOC_FRONT", slots[BAR_PRIMARY], suffix)
    elseif bars[BAR_BACKUP] then
        return HelixLang.L("SKILL_LOC_BACK", slots[BAR_BACKUP], suffix)
    elseif bars[BAR_WEREWOLF] then
        local wwSuffix = (meta and meta.isKnownWW) and HelixLang.L("SKILL_LOC_WW_SAVED") or ""
        return HelixLang.L("SKILL_LOC_WW", slots[BAR_WEREWOLF], suffix, wwSuffix)
    end
    return HelixLang.L("SKILL_LOC_UNKNOWN")
end

local function GetTooltipAnchor(anchorControl)
    local left = anchorControl and anchorControl.GetLeft and anchorControl:GetLeft()
    if type(left) == "number" and left < 420 then
        return LEFT, 20, RIGHT
    end
    return RIGHT, -20, LEFT
end

local function HideSkillTooltip()
    if ClearTooltip then
        if AbilityTooltip then
            ClearTooltip(AbilityTooltip)
        end
        if InformationTooltip then
            ClearTooltip(InformationTooltip)
        end
    end
end

local UpdateSlotInfoText


local function ShowSkillTooltip(anchorControl, abilityId)
    if not anchorControl or not abilityId or not InitializeTooltip or not ClearTooltip then
        return
    end

    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    local isUnresolvedCrafted = (meta and meta.unresolvedCrafted == true)
    local abilityName = isUnresolvedCrafted and "" or CleanAbilityName(GetAbilityName(abilityId))
    local abilityExists = (not DoesAbilityExist) or DoesAbilityExist(abilityId)
    local anchorPoint, offsetX, relPoint = GetTooltipAnchor(anchorControl)

    if AbilityTooltip and AbilityTooltip.SetAbilityId and not isUnresolvedCrafted and abilityExists and abilityName ~= "" then
        ClearTooltip(AbilityTooltip)
        InitializeTooltip(AbilityTooltip, anchorControl, anchorPoint, offsetX, 0, relPoint)
        AbilityTooltip:SetAbilityId(abilityId)
        -- hrskilldebug
        if Rotations.skillDebugMode then
            local idLine = (meta and meta.isCrafted and meta.craftedId)
                and HelixLang.L("SKILL_INFO_CRAFTED", abilityId, meta.craftedId)
                or HelixLang.L("SKILL_INFO_ID", abilityId)
            AbilityTooltip:AddLine(idLine, "", 1, 0.84, 0)
            if HelixSkillDB and HelixSkillDB.ResolveGroup then
                local grp = HelixSkillDB.ResolveGroup(abilityId, LowerText(abilityName), GetCraftedId(abilityId))
                if grp and grp.key then
                    AbilityTooltip:AddLine("SkillDB Group: " .. tostring(grp.key), "", 0.65, 0.9, 1)
                end
            end
        end
        -- ende hrskilldebug
        return
    end

    if InformationTooltip then
        ClearTooltip(InformationTooltip)
        InitializeTooltip(InformationTooltip, anchorControl, anchorPoint, offsetX, 0, relPoint)
        InformationTooltip:AddLine(Rotations.GetAbilityDisplayName(abilityId), "ZoFontHeader3", 1, 0.84, 0)
        local desc = Rotations.GetAbilityDescriptionText(abilityId)
        local r, g, b, a = 1, 1, 1, 1
        if ZO_NORMAL_TEXT and ZO_NORMAL_TEXT.UnpackRGBA then
            r, g, b, a = ZO_NORMAL_TEXT:UnpackRGBA()
        end
        if desc ~= "" then
            InformationTooltip:AddLine(desc, "", r, g, b, a)
        else
            InformationTooltip:AddLine(HelixLang.L("SKILL_NO_DESC"), "", r, g, b, a)
        end
        -- hrskilldebug
        if Rotations.skillDebugMode then
            local idLine = (meta and meta.isCrafted and meta.craftedId)
                and (meta.unresolvedCrafted
                    and HelixLang.L("SKILL_INFO_CRAFTED_UNRES", meta.craftedId)
                    or HelixLang.L("SKILL_INFO_CRAFTED", abilityId, meta.craftedId))
                or HelixLang.L("SKILL_INFO_ID", abilityId)
            InformationTooltip:AddLine(idLine, "", 1, 0.84, 0)
        end
        -- ende hrskilldebug
    end
end

local function HookControlForSlotTooltip(ctrl, slotIdx, onlyHeaderBounds)
    if not ctrl or ctrl._hrTooltipHooked or not ZO_PostHookHandler then
        return
    end
    ctrl._hrTooltipHooked = true
    ZO_PostHookHandler(ctrl, "OnMouseEnter", function(self)
        local abilityId = Rotations.skillSlotIds and Rotations.skillSlotIds[slotIdx]
        if not abilityId then
            return
        end
        if onlyHeaderBounds and GetUIMousePosition and self.GetTop then
            local _, mouseY = GetUIMousePosition()
            local top = self:GetTop()
            if type(mouseY) == "number" and type(top) == "number" and mouseY > (top + 42) then
                return
            end
        end
        ShowSkillTooltip(self, abilityId)
    end)
    ZO_PostHookHandler(ctrl, "OnMouseExit", function()
        HideSkillTooltip()
    end)
end

function Rotations.AttachSkillTooltips()
    if not Rotations.skillSubmenuRefs then
        return
    end
    for refName, slotIdx in pairs(Rotations.skillSubmenuRefs) do
        local submenu = _G[refName]
        if submenu then
            local hookedAny = false
            if submenu.label and (not submenu.label.IsMouseEnabled or submenu.label:IsMouseEnabled()) then
                HookControlForSlotTooltip(submenu.label, slotIdx, false)
                hookedAny = true
            end
            if submenu.icon and submenu.icon.IsMouseEnabled and submenu.icon:IsMouseEnabled() then
                HookControlForSlotTooltip(submenu.icon, slotIdx, false)
                hookedAny = true
            end
            if submenu.arrow and submenu.arrow.IsMouseEnabled and submenu.arrow:IsMouseEnabled() then
                HookControlForSlotTooltip(submenu.arrow, slotIdx, false)
                hookedAny = true
            end
            if not hookedAny then
                if submenu.bg then
                    HookControlForSlotTooltip(submenu.bg, slotIdx, true)
                elseif submenu.label then
                    HookControlForSlotTooltip(submenu.label, slotIdx, false)
                end
            end
            if not submenu._hrLazyInfoHooked and ZO_PostHookHandler then
                submenu._hrLazyInfoHooked = true
                local targetClickCtrl = submenu.bg or submenu.label or submenu
                ZO_PostHookHandler(targetClickCtrl, "OnMouseUp", function()
                    zo_callLater(function()
                        if submenu.open then
                            UpdateSlotInfoText(slotIdx)
                        end
                    end, 10)
                end)
            end
        end
    end
end


-- Dynamische Hilfsfunktionen für Live-Menü-Aktualisierung ohne ReloadUI
local function GetSortedSlottedAbilityIds()
    local sortedIds = {}
    for abilityId in pairs(Rotations.SlottedAbilities) do
        table.insert(sortedIds, abilityId)
    end
    table.sort(sortedIds, function(a, b)
        local barsA, barsB = Rotations.AbilityBars[a] or {}, Rotations.AbilityBars[b] or {}
        local slotsA, slotsB = Rotations.AbilitySlots[a] or {}, Rotations.AbilitySlots[b] or {}
        local function BarGroup(bars)
            if bars[BAR_PRIMARY] and not bars[BAR_BACKUP] then return 1 end
            if bars[BAR_BACKUP] and not bars[BAR_PRIMARY] then return 2 end
            if bars[BAR_PRIMARY] and bars[BAR_BACKUP] then return 3 end
            if bars[BAR_WEREWOLF] then return 4 end
            return 5
        end
        local groupA, groupB = BarGroup(barsA), BarGroup(barsB)
        if groupA ~= groupB then
            return groupA < groupB
        end
        local slotA = slotsA[BAR_PRIMARY] or slotsA[BAR_BACKUP] or slotsA[BAR_WEREWOLF] or 99
        local slotB = slotsB[BAR_PRIMARY] or slotsB[BAR_BACKUP] or slotsB[BAR_WEREWOLF] or 99
        if slotA ~= slotB then
            return slotA < slotB
        end
        return a < b
    end)
    if #sortedIds > MAX_MENU_SKILLS then
        local trimmed = {}
        for i = 1, MAX_MENU_SKILLS do
            trimmed[i] = sortedIds[i]
        end
        return trimmed
    end
    return sortedIds
end


local function BuildSkillHeaderText(abilityId)
    local name = Rotations.GetAbilityDisplayName(abilityId)
    local iconPath = Rotations.GetAbilityDisplayIcon(abilityId)
    local locText = FormatBarAndSlot(abilityId)
    return string.format("|t24:24:%s|t %s (%s)", iconPath, name, locText)
end

local function FormatSkillStackTags(abilityId, cfg, settings, compact)
    if not cfg then
        return ""
    end
    local isDe = (HelixLang and HelixLang.ActiveLanguage == "de")
    local reqWord = compact and "!" or (isDe and ", Pflicht" or ", Required")
    local parts = {}

    local cMode = cfg.cruxMode or "OFF"
    if cMode == "AT_LEAST" or cMode == "BELOW" then
        local cReq = math.max(1, math.floor((cfg.cruxStacks or 3) + 0.5))
        local op = (cMode == "AT_LEAST") and ">=" or "<"
        local cruxWord = isDe and "Krux" or "Crux"
        local suffix = (cfg.cruxOnly == true) and reqWord or ""
        table.insert(parts, string.format(compact and (cruxWord .. "%s%d%s") or (cruxWord .. " %s %d%s"), op, cReq, suffix))
    end

    local sMode = cfg.stackMode or "AUTO"
    local lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    if sMode == "DISABLED" then
        table.insert(parts, compact and (isDe and "St:Aus" or "St:Off") or (isDe and "Stacks: Aus" or "Stacks: Off"))
    elseif sMode ~= "AUTO" then
        local sReq = GetEffectiveStackThreshold(abilityId, lName, cfg, settings)
        local isTarget = (sMode == "TARGET_AT_LEAST" or sMode == "TARGET_BELOW")
        local op = (sMode == "AT_LEAST" or sMode == "TARGET_AT_LEAST") and ">=" or "<"
        local suffix = (cfg.stackOnly == true) and reqWord or ""
        local buffQ = Trim(cfg.stackBuffName or "")
        local bInfo = (not compact and buffQ ~= "") and (" (" .. buffQ .. ")") or ""
        if isTarget then
            table.insert(parts, string.format(compact and (isDe and "ZSt%s%d%s" or "TSt%s%d%s") or (isDe and "Ziel-Stacks %s %d%s%s" or "Target Stacks %s %d%s%s"), op, sReq, suffix, bInfo))
        else
            table.insert(parts, string.format(compact and "St%s%d%s" or "Stacks %s %d%s%s", op, sReq, suffix, bInfo))
        end
    else
        local linkedRule = FindLinkedStackRule(abilityId, lName, cfg)
        if cfg.stackThreshold and cfg.stackThreshold > 0 and (IsBuiltinStackSkill(abilityId, lName) or linkedRule) then
            local thr = math.floor(cfg.stackThreshold + 0.5)
            table.insert(parts, string.format(compact and "StAuto:%d" or "Stacks Auto: %d", thr))
        elseif linkedRule and linkedRule.kind ~= "CRUX" then
            local src = Rotations.StackRuleSources[linkedRule.key] or "default"
            local srcTag = (src == "default") and "DB" or "OV"
            local excl = (linkedRule.only == true) and reqWord or ""
            table.insert(parts, string.format(compact and "%s:%s%d%s" or "StackDB(%s): %s %d%s", srcTag, linkedRule.operator, linkedRule.threshold, excl))
        end
    end

    if #parts == 0 then
        return ""
    end
    if compact then
        return ",[" .. table.concat(parts, ";") .. "]"
    end
    return " [" .. table.concat(parts, " | ") .. "]"
end

local function BuildSkillCombinedDescription(abilityId)
    local name = Rotations.GetAbilityDisplayName(abilityId)
    local lName = LowerText(name)
    local apiDurationSec = Rotations.GetAbilityApiDurationMs(abilityId) / 1000
    local locText = FormatBarAndSlot(abilityId)
    local meta = Rotations.AbilityMeta[abilityId]
    local idText
    if meta and meta.isCrafted and meta.craftedId then
        if meta.unresolvedCrafted then
            idText = HelixLang.L("SKILL_INFO_CRAFTED_UNRES", meta.craftedId)
        else
            idText = HelixLang.L("SKILL_INFO_CRAFTED", abilityId, meta.craftedId)
        end
    else
        idText = HelixLang.L("SKILL_INFO_ID", abilityId)
    end

    local descDur = Rotations.GetAutoDurationSeconds(abilityId)
    local fallbackDur = GetFallbackDurationSeconds(abilityId, lName)
    local durText = HelixLang.L("SKILL_INFO_API_DUR", apiDurationSec)
    if apiDurationSec < 2 or (apiDurationSec <= 3 and ((descDur and descDur >= 5) or fallbackDur >= 5)) then
        if descDur and descDur > 0 then
            durText = HelixLang.L("SKILL_INFO_API_DESC_DUR", apiDurationSec, descDur)
        elseif fallbackDur > 0 then
            durText = HelixLang.L("SKILL_INFO_API_FB_DUR", apiDurationSec, fallbackDur)
        end
    end

    local slotsForCost = Rotations.AbilitySlots[abilityId] or {}
    local costBarIdx = slotsForCost[BAR_PRIMARY] and BAR_PRIMARY or (slotsForCost[BAR_BACKUP] and BAR_BACKUP or BAR_WEREWOLF)
    local costSlotIdx = costBarIdx and slotsForCost[costBarIdx] or nil
    local sCost, sPower = GetEffectiveSkillCost(abilityId, costBarIdx, costSlotIdx)
    local wTag = IsWeaponSkill(abilityId, lName) and HelixLang.L("SKILL_INFO_WEAPON_TAG") or ""
    local costText = (sCost > 0 and sPower) and HelixLang.L("SKILL_INFO_COST", sCost, GetPowerTypeShortName(sPower)) or ""

    local profile = Rotations.GetCurrentProfile()
    local cfgForInfo = profile and profile.skills and profile.skills[abilityId] or nil
    local stackTag = FormatSkillStackTags(abilityId, cfgForInfo, profile and profile.settings, false)

    local dbTag = ""
    if Rotations.skillDebugMode and HelixSkillDB and HelixSkillDB.ResolveGroup then
        local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
        if grp and grp.key then
            dbTag = " [DB:" .. tostring(grp.key) .. "]"
        end
    end

    local infoText = string.format("%s - %s%s%s - %s%s%s", idText, locText, wTag, dbTag, durText, costText, stackTag)
    local skillDesc = Rotations.GetAbilityDescriptionText(abilityId)
    if skillDesc ~= "" then
        return infoText .. "\n\n" .. skillDesc
    end
    return infoText
end

local function BuildStackThresholdTooltip(abilityId)
    local lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local profile = Rotations.GetCurrentProfile()
    local settings = profile and profile.settings
    local cfg = profile and profile.skills and profile.skills[abilityId] or nil
    local linkedRule = FindLinkedStackRule(abilityId, lName, cfg)
    if linkedRule and linkedRule.kind ~= "CRUX" then
        local src = Rotations.StackRuleSources[linkedRule.key] or "default"
        local srcText = (src == "override")
            and HelixLang.L("STACK_SRC_OVERRIDE")
            or ((src == "new") and HelixLang.L("STACK_SRC_NEW") or "StackData.lua")
        return HelixLang.L("OPT_SKILL_STACK_THR_DB_TT", srcText, linkedRule.operator, linkedRule.threshold, linkedRule.name)
    end
    if IsFocusStackSkill(abilityId, lName) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.mercilessStacks or 4)
    elseif IsMoltenWhipSkill(abilityId, lName) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.whipStacks or 3)
    elseif IsStoneGiantSkill(lName, abilityId) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.stoneGiantTargetStacks or 3)
    elseif IsBoundArmamentsSkill(lName, abilityId) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", 4)
    end
    return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.mercilessStacks or 4)
end

local function BuildExecSliderTooltip(abilityId)
    local autoExecPct = Rotations.GetAutoExecuteThresholdPct(abilityId)
    if autoExecPct then
        return HelixLang.L("OPT_SKILL_EXEC_AUTO_TT", autoExecPct)
    end
    return HelixLang.L("OPT_SKILL_EXEC_DEF_TT")
end

local function SetDescriptionControlText(ctrl, txt)
    if not ctrl then
        return
    end
    if ctrl.data then
        ctrl.data.text = txt
    end
    if ctrl.desc and ctrl.desc.SetText then
        ctrl.desc:SetText(txt)
    end
    if ctrl.UpdateValue then
        ctrl:UpdateValue()
    end
end

local function GetSlotSkillConfig(slotIdx)
    local id = Rotations.skillSlotIds and Rotations.skillSlotIds[slotIdx]
    if id then
        return Rotations.EnsureSkillConfig(id), id
    end
    return nil, nil
end

UpdateSlotInfoText = function(slotIdx)
    local id = Rotations.skillSlotIds and Rotations.skillSlotIds[slotIdx]
    if not id then
        return
    end
    local infoCtrl = _G["HelixRotations_SkillInfoSlot_" .. tostring(slotIdx)]
    if infoCtrl then
        SetDescriptionControlText(infoCtrl, BuildSkillCombinedDescription(id))
    end
end


function Rotations.RefreshSkillMenu()
    if not Rotations.menuBuilt then
        return
    end
    local sortedIds = GetSortedSlottedAbilityIds()
    local poolSize = Rotations.skillPoolSize or 0
    local defaultExecPct = math.floor((Rotations.GetCurrentProfile().settings.execThreshold or 0.25) * 100 + 0.5)
    local defaultHealPct = math.floor((Rotations.GetCurrentProfile().settings.healThreshold or 0.50) * 100 + 0.5)

    for slotIdx = 1, poolSize do
        local id = sortedIds[slotIdx]
        Rotations.skillSlotIds[slotIdx] = id
        local submenu = _G["HelixRotations_SkillSubmenuSlot_" .. tostring(slotIdx)]
        if id then
            if submenu then
                local headerText = BuildSkillHeaderText(id)
                if submenu.data then
                    submenu.data.name = headerText
                end
                if submenu.label and submenu.label.SetText then
                    submenu.label:SetText(headerText)
                end
                if submenu.SetMouseEnabled then
                    submenu:SetMouseEnabled(true)
                end
                submenu:SetHidden(false)
            end

            local infoCtrl = _G["HelixRotations_SkillInfoSlot_" .. tostring(slotIdx)]
            if infoCtrl then
                SetDescriptionControlText(infoCtrl, BuildSkillCombinedDescription(id))
            end

            local execCtrl = _G["HelixRotations_SkillExecSlot_" .. tostring(slotIdx)]
            if execCtrl and execCtrl.data then
                execCtrl.data.tooltip = BuildExecSliderTooltip(id)
                local autoExecPct = Rotations.GetAutoExecuteThresholdPct(id)
                execCtrl.data.default = autoExecPct or defaultExecPct
            end

            local healCtrl = _G["HelixRotations_SkillHealSlot_" .. tostring(slotIdx)]
            if healCtrl and healCtrl.data then
                healCtrl.data.default = defaultHealPct
            end

            local stackThrCtrl = _G["HelixRotations_SkillStackThrSlot_" .. tostring(slotIdx)]
            if stackThrCtrl and stackThrCtrl.data then
                stackThrCtrl.data.tooltip = BuildStackThresholdTooltip(id)
                stackThrCtrl.data.default = 0
            end
        else
            if submenu then
                if submenu.animation and submenu.animation.Stop then
                    submenu.animation:Stop()
                end
                if submenu.open then
                    submenu.open = false
                    if submenu.scroll then
                        submenu.scroll:SetHidden(true)
                    end
                    if submenu.arrow and submenu.arrow.SetTextureRotation then
                        submenu.arrow:SetTextureRotation(0)
                    end
                end
                if submenu.data then
                    submenu.data.name = ""
                end
                if submenu.label and submenu.label.SetText then
                    submenu.label:SetText("")
                end
                if submenu.SetMouseEnabled then
                    submenu:SetMouseEnabled(false)
                end
                submenu:SetHidden(true)
            end
        end
    end

    if #sortedIds > poolSize then
        if Rotations._lastOverflowCount ~= #sortedIds then
            Rotations._lastOverflowCount = #sortedIds
            ChatMsg(HelixLang.L("MSG_POOL_OVERFLOW", #sortedIds, poolSize, #sortedIds))
        end
    else
        Rotations._lastOverflowCount = nil
    end
end

function Rotations.RefreshStackExportMenu()
    if not Rotations.menuBuilt then
        return
    end
    local statusCtrl = _G["HelixRotations_StackDBStatus"]
    if statusCtrl then
        SetDescriptionControlText(statusCtrl, Rotations.BuildStackDBStatusText())
    end
    local isDe = (HelixLang and HelixLang.ActiveLanguage == "de")
    local keys = Rotations.GetStackOverrideAndNewKeys()
    local poolSize = Rotations.StackExportPoolSize or 20
    for i = 1, poolSize do
        local key = keys[i]
        Rotations.StackExportSlotKeys[i] = key
        local cb = _G["HelixRotations_StackExportSlot_" .. tostring(i)]
        if cb then
            if key then
                local rule = Rotations.EffectiveStackRules[key]
                local src = Rotations.StackRuleSources[key] or "new"
                local srcLabel = (src == "override")
                    and string.upper(HelixLang.L("STACK_SRC_OVERRIDE"))
                    or string.upper(HelixLang.L("STACK_SRC_NEW"))
                local isPend = Rotations.sv and Rotations.sv.pendingStackExport
                    and Rotations.sv.pendingStackExport.rules
                    and (Rotations.sv.pendingStackExport.rules[key] ~= nil)
                local pendLabel = isPend and (isDe and " [vorgemerkt]" or " [queued]") or ""
                local label = string.format("[%s] %s – %s (%s %d, %s)%s",
                    srcLabel, FormatStackRuleKey(key), rule and rule.name or tostring(key),
                    rule and rule.operator or ">=", rule and rule.threshold or 1,
                    rule and rule.target or "player", pendLabel)
                if cb.data then
                    cb.data.name = label
                end
                if cb.label and cb.label.SetText then
                    cb.label:SetText(label)
                end
                cb:SetHidden(false)
            else
                if cb.data then
                    cb.data.name = ""
                end
                if cb.label and cb.label.SetText then
                    cb.label:SetText("")
                end
                cb:SetHidden(true)
            end
        end
    end
end

function Rotations.RefreshMenu(updateSkillList)
    if not Rotations.menuBuilt or Rotations._refreshingMenu then
        return
    end
    Rotations._refreshingMenu = true
    local ok, err = pcall(function()
        Rotations.RefreshStackExportMenu()
        local dd = _G["HelixRotations_ProfileDropdown"]
        if dd then
            local names = Rotations.GetProfileNames()
            if dd.data then
                dd.data.choices = names
            end
            if dd.UpdateChoices then
                dd:UpdateChoices(names)
            end
            if dd.UpdateValue then
                dd:UpdateValue()
            end
        end
        if updateSkillList then
            Rotations.RefreshSkillMenu()
        end
        if Rotations.menuControlsCreated and CALLBACK_MANAGER and CALLBACK_MANAGER.FireCallbacks and Rotations.panel then
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", Rotations.panel)
        end
    end)
    Rotations._refreshingMenu = false
    if not ok and err then
        ChatMsg(HelixLang.L("MSG_MENU_REFRESH_ERR", tostring(err)))
    end
end

function Rotations.BuildMenu()
    if Rotations.menuBuilt then
        return
    end
    local LAM = LibAddonMenu2
    if not LAM then
        return
    end

    Rotations.menuBuilt = true
    local charName = GetUnitName("player") or "Charakter"

    local panelData = {
        type = "panel",
        name = Rotations.displayName,
        displayName = "|cFFD700Helix Rotations|r Remaster (Multiclass)",
        author = "@magikyr Remaster Orginal:@helixanon v0.6.1 (Updated v" .. Rotations.addonVersionStr .. ")",
        version = Rotations.addonVersionStr,
        registerForRefresh = true,
    }
    Rotations.panel = LAM:RegisterAddonPanel("HelixRotationsPanel", panelData)
    Rotations.skillSubmenuRefs = {}

        if CALLBACK_MANAGER and CALLBACK_MANAGER.RegisterCallback then
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
            if panel == Rotations.panel then
                Rotations.menuControlsCreated = true
                Rotations._justCreatedControls = true
                Rotations.AttachSkillTooltips()
                Rotations.RefreshMenu(true)
            end
        end)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
            if panel == Rotations.panel then
                Rotations.menuIsOpen = true
                if Rotations._justCreatedControls then
                    Rotations._justCreatedControls = false
                    return
                end
                if not next(Rotations.SlottedAbilities) then
                    Rotations.ScanHotbars(true)
                end
                if Rotations.menuControlsCreated then
                    Rotations.RefreshMenu(true)
                end
            end
        end)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
            if panel == Rotations.panel then
                Rotations.menuIsOpen = false
                HideSkillTooltip()
            end
        end)
    end

    local newProfileNameInput = ""

    local options = {
        -- Addon pro Charakter aktivieren / deaktivieren
        {
            type = "checkbox",
            name = HelixLang.L("OPT_CHAR_ENABLE", charName),
            tooltip = HelixLang.L("OPT_CHAR_ENABLE_TT"),
            getFunc = function() return Rotations.IsCharacterEnabled() end,
            setFunc = function(val) Rotations.SetCharacterEnabled(val, false) end,
            default = true,
        },


        -- Sprach-Umschalter (Localization.lua)
        {
            type = "dropdown",
            name = HelixLang.L("OPT_LANG_NAME"),
            tooltip = HelixLang.L("OPT_LANG_TOOLTIP"),
            choices = {
                HelixLang.L("OPT_LANG_AUTO"),
                HelixLang.L("OPT_LANG_DE"),
                HelixLang.L("OPT_LANG_EN"),
                HelixLang.L("OPT_LANG_FR"),
                HelixLang.L("OPT_LANG_IT"),
            },
            choicesValues = { "auto", "de", "en", "fr", "it" },
            getFunc = function()
                return (Rotations.sv and Rotations.sv.ui and Rotations.sv.ui.language) or "auto"
            end,
            setFunc = function(val)
                Rotations.sv.ui.language = val or "auto"
                HelixLang.SetLanguage(Rotations.sv.ui.language)
                Rotations.RefreshMenu(true)
                Rotations.ApplyUI()
            end,
            default = "auto",
            requiresReload = true,
        },

        -- Profile
        {
            type = "header",
            name = HelixLang.L("HDR_PROFILES", charName),
        },
        {
            type = "description",
            text = HelixLang.L("DESC_PROFILES"),
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_PROFILE_ACTIVE"),
            tooltip = HelixLang.L("OPT_PROFILE_ACTIVE_TT"),
            reference = "HelixRotations_ProfileDropdown",
            choices = Rotations.GetProfileNames(),
            getFunc = function() return Rotations.GetActiveProfileName() end,
            setFunc = function(val)
                if Rotations.SetActiveProfile(val, true) then
                    zo_callLater(function()
                        Rotations.RefreshMenu(true)
                        Rotations.ApplyUI()
                    end, 10)
                end
            end,
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_PROFILE_NAME"),
            tooltip = HelixLang.L("OPT_PROFILE_NAME_TT"),
            getFunc = function() return newProfileNameInput end,
            setFunc = function(val) newProfileNameInput = val end,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_CREATE"),
            tooltip = HelixLang.L("BTN_PROFILE_CREATE_TT"),
            func = function()
                if Rotations.CreateProfile(newProfileNameInput, nil, true) then
                    newProfileNameInput = ""
                    Rotations.RefreshMenu(true)
                    Rotations.ApplyUI()
                end
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_CLONE"),
            tooltip = HelixLang.L("BTN_PROFILE_CLONE_TT"),
            func = function()
                local current = Rotations.GetActiveProfileName()
                if Rotations.CreateProfile(newProfileNameInput, current, true) then
                    newProfileNameInput = ""
                    Rotations.RefreshMenu(true)
                    Rotations.ApplyUI()
                end
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_RENAME"),
            tooltip = HelixLang.L("BTN_PROFILE_RENAME_TT"),
            func = function()
                local current = Rotations.GetActiveProfileName()
                if Rotations.RenameProfile(current, newProfileNameInput, true) then
                    newProfileNameInput = ""
                    Rotations.RefreshMenu(false)
                end
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_DELETE"),
            tooltip = HelixLang.L("BTN_PROFILE_DELETE_TT"),
            warning = HelixLang.L("WARN_PROFILE_DELETE"),
            func = function()
                if Rotations.DeleteProfile(Rotations.GetActiveProfileName(), true) then
                    Rotations.RefreshMenu(true)
                    Rotations.ApplyUI()
                end
            end,
            width = "half",
        },

        -- Anzeige & Performance
        {
            type = "header",
            name = HelixLang.L("HDR_DISPLAY"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_UNLOCK_POS"),
            tooltip = HelixLang.L("OPT_UNLOCK_POS_TT"),
            getFunc = function() return Rotations.sv.ui.unlocked end,
            setFunc = function(val)
                Rotations.sv.ui.unlocked = val
                Rotations.ApplyUI()
            end,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_TEST_MODE"),
            tooltip = HelixLang.L("OPT_TEST_MODE_TT"),
            getFunc = function() return Rotations.testMode end,
            setFunc = function(val)
                Rotations.testMode = val
                Rotations.ApplyUI()
            end,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ICON_SIZE"),
            min = 40, max = 128, step = 1,
            getFunc = function() return Rotations.sv.ui.iconSize end,
            setFunc = function(val)
                Rotations.sv.ui.iconSize = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 75,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_UPDATE_INTERVAL"),
            tooltip = HelixLang.L("OPT_UPDATE_INTERVAL_TT"),
            min = 50, max = 300, step = 10,
            getFunc = function() return Rotations.sv.ui.updateIntervalMs or 100 end,
            setFunc = function(val)
                Rotations.sv.ui.updateIntervalMs = val
                Rotations._activeUpdateIntervalMs = nil
                Rotations.RegisterUpdateLoop()
            end,
            width = "half",
            default = 100,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_UPDATE_INTERVAL_GRP"),
            tooltip = HelixLang.L("OPT_UPDATE_INTERVAL_GRP_TT"),
            min = 50, max = 400, step = 10,
            getFunc = function() return Rotations.sv.ui.updateIntervalGroupMs or 180 end,
            setFunc = function(val)
                Rotations.sv.ui.updateIntervalGroupMs = val
                Rotations._activeUpdateIntervalMs = nil
                Rotations.RegisterUpdateLoop()
            end,
            width = "half",
            default = 180,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_UPDATE_INTERVAL_OOC"),
            tooltip = HelixLang.L("OPT_UPDATE_INTERVAL_OOC_TT"),
            min = 100, max = 1000, step = 50,
            getFunc = function() return Rotations.sv.ui.updateIntervalOocMs or 500 end,
            setFunc = function(val)
                Rotations.sv.ui.updateIntervalOocMs = val
                Rotations._activeUpdateIntervalMs = nil
                Rotations.RegisterUpdateLoop()
            end,
            width = "half",
            default = 500,
        },


        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_KEYBIND"),
            getFunc = function() return Rotations.sv.ui.showKeybind end,
            setFunc = function(val)
                Rotations.sv.ui.showKeybind = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_BARSWAP"),
            getFunc = function() return Rotations.sv.ui.showBarSwap end,
            setFunc = function(val)
                Rotations.sv.ui.showBarSwap = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_PROC_GLOW"),
            getFunc = function() return Rotations.sv.ui.showProcGlow end,
            setFunc = function(val)
                Rotations.sv.ui.showProcGlow = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_BADGE"),
            getFunc = function() return Rotations.sv.ui.showBadge end,
            setFunc = function(val)
                Rotations.sv.ui.showBadge = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_RESET_POS"),
            func = function()
                Rotations.sv.ui.point = CENTER
                Rotations.sv.ui.relPoint = CENTER
                Rotations.sv.ui.offsetX = 0
                Rotations.sv.ui.offsetY = 150
                Rotations.ApplyUI()
            end,
        },

        -- Light-Attack-Erinnerung
        {
            type = "header",
            name = HelixLang.L("HDR_LA"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_LA_ENABLE"),
            tooltip = HelixLang.L("OPT_LA_ENABLE_TT"),
            getFunc = function() return Rotations.sv.ui.laReminderEnabled ~= false end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderEnabled = val
                Rotations.ApplyUI()
            end,
            default = true,
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_LA_SIDE"),
            tooltip = HelixLang.L("OPT_LA_SIDE_TT"),
            choices = { HelixLang.L("OPT_LA_SIDE_LEFT"), HelixLang.L("OPT_LA_SIDE_RIGHT") },
            choicesValues = { "left", "right" },
            getFunc = function() return Rotations.sv.ui.laReminderSide or "left" end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderSide = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = "left",
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_LA_OFFSET"),
            min = 0, max = 40, step = 1,
            getFunc = function() return Rotations.sv.ui.laReminderOffset or 8 end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderOffset = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = 8,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_LA_SIZE"),
            min = 28, max = 75, step = 1,
            getFunc = function() return Rotations.sv.ui.laReminderSize or 46 end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderSize = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            default = 46,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_LA_HIDE_CHANNEL"),
            tooltip = HelixLang.L("OPT_LA_HIDE_CHANNEL_TT"),
            getFunc = function() return Rotations.sv.ui.laHideDuringChannel ~= false end,
            setFunc = function(val)
                Rotations.sv.ui.laHideDuringChannel = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_LA_WEAPON_ICON"),
            tooltip = HelixLang.L("OPT_LA_WEAPON_ICON_TT"),
            getFunc = function() return Rotations.sv.ui.laUseWeaponIcon == true end,
            setFunc = function(val)
                Rotations.sv.ui.laUseWeaponIcon = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = false,
        },

        -- Ultimate-Anzeige
        {
            type = "header",
            name = HelixLang.L("HDR_ULTI"),
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_ULTI_MODE"),
            tooltip = HelixLang.L("OPT_ULTI_MODE_TT"),
            choices = {
                HelixLang.L("OPT_ULTI_MODE_OFF"),
                HelixLang.L("OPT_ULTI_MODE_OVERLAY"),
                HelixLang.L("OPT_ULTI_MODE_INLINE"),
                HelixLang.L("OPT_ULTI_MODE_BOTH"),
            },
            choicesValues = { "OFF", "OVERLAY", "INLINE", "BOTH" },
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiDisplayMode or "OVERLAY" end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.ultiDisplayMode = val
                Rotations.ApplyUI()
            end,
            default = "OVERLAY",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_ULTI_BAR"),
            tooltip = HelixLang.L("OPT_ULTI_BAR_TT"),
            choices = {
                HelixLang.L("OPT_ULTI_BAR_BOTH"),
                HelixLang.L("OPT_ULTI_BAR_AUTO_BACK"),
                HelixLang.L("OPT_ULTI_BAR_AUTO_FRONT"),
                HelixLang.L("OPT_ULTI_BAR_FRONT"),
                HelixLang.L("OPT_ULTI_BAR_BACK"),
                HelixLang.L("OPT_ULTI_BAR_ACTIVE"),
            },
            choicesValues = { "BOTH_SIDE_BY_SIDE", "AUTO_BACK", "AUTO_FRONT", "FRONT", "BACK", "ACTIVE" },
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiBarMode or "BOTH_SIDE_BY_SIDE" end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.ultiBarMode = val
                Rotations.ApplyUI()
            end,
            default = "BOTH_SIDE_BY_SIDE",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_ULTI_VIS"),
            choices = {
                HelixLang.L("OPT_ULTI_VIS_COMBAT_TARGET"),
                HelixLang.L("OPT_ULTI_VIS_TARGET"),
                HelixLang.L("OPT_ULTI_VIS_ALWAYS"),
            },
            choicesValues = { "COMBAT_OR_TARGET", "TARGET_ONLY", "ALWAYS" },
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiVisibility or "COMBAT_OR_TARGET" end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.ultiVisibility = val end,
            default = "COMBAT_OR_TARGET",
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_MIN_OVERRIDE"),
            tooltip = HelixLang.L("OPT_ULTI_MIN_OVERRIDE_TT"),
            min = 0, max = 500, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiMinOverride or 0 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.ultiMinOverride = val end,
            default = 0,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_SIZE"),
            min = 36, max = 110, step = 1,
            getFunc = function() return Rotations.sv.ui.ultiSize or 58 end,
            setFunc = function(val)
                Rotations.sv.ui.ultiSize = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 58,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_GAP"),
            min = 2, max = 60, step = 1,
            getFunc = function() return Rotations.sv.ui.ultiGap or 10 end,
            setFunc = function(val)
                Rotations.sv.ui.ultiGap = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 10,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_GLOW"),
            getFunc = function() return Rotations.sv.ui.ultiGlow end,
            setFunc = function(val)
                Rotations.sv.ui.ultiGlow = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_SHOW_COST"),
            getFunc = function() return Rotations.sv.ui.ultiShowCost end,
            setFunc = function(val)
                Rotations.sv.ui.ultiShowCost = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_SIDE_GAP"),
            min = 0, max = 30, step = 1,
            getFunc = function() return Rotations.sv.ui.ultiSideGap or 8 end,
            setFunc = function(val)
                Rotations.sv.ui.ultiSideGap = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 8,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_SHOW_BARLABEL"),
            getFunc = function() return Rotations.sv.ui.ultiShowBarLabel ~= false end,
            setFunc = function(val)
                Rotations.sv.ui.ultiShowBarLabel = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_WW_REVERT"),
            tooltip = HelixLang.L("OPT_ULTI_WW_REVERT_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiAllowWerewolfRevert == true end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.ultiAllowWerewolfRevert = val end,
            default = false,
        },

        -- Rotations-Logik, Opener & Procs
        {
            type = "header",
            name = HelixLang.L("HDR_LOGIC"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_OAKENSOUL"),
            tooltip = HelixLang.L("OPT_OAKENSOUL_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.detectOakensoul ~= false end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.detectOakensoul = val
                Rotations.UpdateOakensoulState()
                Rotations.ApplyUI()
            end,
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_HA_BUILD"),
            tooltip = HelixLang.L("OPT_HA_BUILD_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.haBuildMode == true end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.haBuildMode = (val == true)
                Rotations.ApplyUI()
            end,
            default = false,
        },

        {
            type = "checkbox",
            name = HelixLang.L("OPT_WEAPON_FIRST"),
            tooltip = HelixLang.L("OPT_WEAPON_FIRST_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.weaponPriorityFirst ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.weaponPriorityFirst = val end,
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_USE_OPENER"),
            tooltip = HelixLang.L("OPT_USE_OPENER_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useOpener ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useOpener = val end,
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_EXEC_THRESHOLD"),
            tooltip = HelixLang.L("OPT_EXEC_THRESHOLD_TT"),
            min = 5, max = 50, step = 1,
            getFunc = function()
                return math.floor((Rotations.GetCurrentProfile().settings.execThreshold or 0.25) * 100 + 0.5)
            end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.execThreshold = val / 100
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 25,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_HEAL_THRESHOLD"),
            tooltip = HelixLang.L("OPT_HEAL_THRESHOLD_TT"),
            min = 10, max = 95, step = 5,
            getFunc = function()
                return math.floor((Rotations.GetCurrentProfile().settings.healThreshold or 0.50) * 100 + 0.5)
            end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.healThreshold = val / 100
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 50,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_REFRESH_BUFFER"),
            tooltip = HelixLang.L("OPT_REFRESH_BUFFER_TT"),
            min = 0, max = 30, step = 1,
            getFunc = function()
                return math.floor((Rotations.GetCurrentProfile().settings.refreshBuffer or 0.0) * 10 + 0.5)
            end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.refreshBuffer = val / 10
            end,
            default = 0,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_BUILTIN_PROCS"),
            tooltip = HelixLang.L("OPT_BUILTIN_PROCS_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useBuiltinProcs ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useBuiltinProcs = val end,
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_MERCILESS_STACKS"),
            tooltip = HelixLang.L("OPT_MERCILESS_STACKS_TT"),
            min = 1, max = 10, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.mercilessStacks or 4 end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.mercilessStacks = val
                Rotations.RefreshSkillMenu()
            end,
            default = 4,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_WHIP_ONLY_FULL"),
            tooltip = HelixLang.L("OPT_WHIP_ONLY_FULL_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.whipOnlyAtFullStacks ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.whipOnlyAtFullStacks = val end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_WHIP_STACKS"),
            min = 1, max = 5, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.whipStacks or 3 end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.whipStacks = val
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 3,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_STONE_HELPER"),
            tooltip = HelixLang.L("OPT_STONE_HELPER_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useStoneGiantHelper ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useStoneGiantHelper = val end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_STONE_STACKS"),
            min = 1, max = 3, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.stoneGiantTargetStacks or 3 end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.stoneGiantTargetStacks = val
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 3,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_SUGGEST_OPENER"),
            tooltip = HelixLang.L("BTN_SUGGEST_OPENER_TT"),
            warning = HelixLang.L("WARN_SUGGEST_OPENER"),
            func = function()
                Rotations.ApplySuggestedOpener()
                Rotations.RefreshMenu(true)
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_REAPPLY_SMART"),
            tooltip = HelixLang.L("BTN_REAPPLY_SMART_TT"),
            warning = HelixLang.L("WARN_REAPPLY_SMART"),
            func = function()
                Rotations.ReapplySmartDefaultsToProfile()
                Rotations.RefreshMenu(true)
            end,
            width = "half",
        },

        -- Ressourcen- & Sustain-Schutz
        {
            type = "header",
            name = HelixLang.L("HDR_SUSTAIN"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_RES_CHECK"),
            tooltip = HelixLang.L("OPT_RES_CHECK_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useResourceCheck ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useResourceCheck = val end,
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_LOW_RES_PCT"),
            tooltip = HelixLang.L("OPT_LOW_RES_PCT_TT"),
            min = 0, max = 60, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.lowResourcePct or 20 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.lowResourcePct = val end,
            width = "half",
            default = 20,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_HA_HINT"),
            tooltip = HelixLang.L("OPT_HA_HINT_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.showHeavyAttackHint ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.showHeavyAttackHint = val end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_HA_RES_PCT"),
            tooltip = HelixLang.L("OPT_HA_RES_PCT_TT"),
            min = 0, max = 50, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.haResourcePct or 15 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.haResourcePct = val end,
            disabled = function() return not Rotations.GetCurrentProfile().settings.showHeavyAttackHint end,
            width = "half",
            default = 15,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_TALONS_MIN_PCT"),
            tooltip = HelixLang.L("OPT_TALONS_MIN_PCT_TT"),
            min = 0, max = 90, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.talonsMinResourcePct or 45 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.talonsMinResourcePct = val end,
            width = "half",
            default = 45,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_TALONS_MIN_INT"),
            tooltip = HelixLang.L("OPT_TALONS_MIN_INT_TT"),
            min = 0, max = 15, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.talonsMinIntervalSec or 0 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.talonsMinIntervalSec = val end,
            width = "half",
            default = 0,
        },
    }

    -- StackData.lua Submenu (Overrides & Sync-Export)
    local stackControls = {
        {
            type = "description",
            reference = "HelixRotations_StackDBStatus",
            text = Rotations.BuildStackDBStatusText(),
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_QUERY"),
            tooltip = HelixLang.L("OPT_STACK_QUERY_TT"),
            getFunc = function() return Rotations.StackEditorState.query or "" end,
            setFunc = function(val) Rotations.StackEditorState.query = val or "" end,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_LOAD"),
            tooltip = HelixLang.L("BTN_STACK_LOAD_TT"),
            func = function()
                Rotations.LoadStackRuleIntoEditor(Rotations.StackEditorState.query)
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_LIVE"),
            tooltip = HelixLang.L("BTN_STACK_LIVE_TT"),
            func = function()
                ChatMsg(Rotations.GetStackRuleLiveStatusText(Rotations.StackEditorState.query))
            end,
            width = "half",
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_NAME"),
            tooltip = HelixLang.L("OPT_STACK_NAME_TT"),
            getFunc = function() return Rotations.StackEditorState.name or "" end,
            setFunc = function(val) Rotations.StackEditorState.name = val or "" end,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_STACK_THR"),
            min = 1, max = 10, step = 1,
            getFunc = function() return Rotations.StackEditorState.threshold or 5 end,
            setFunc = function(val) Rotations.StackEditorState.threshold = val end,
            width = "half",
            default = 5,
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_STACK_OP"),
            choices = { HelixLang.L("OPT_STACK_OP_GE"), HelixLang.L("OPT_STACK_OP_LT") },
            choicesValues = { ">=", "<" },
            getFunc = function() return Rotations.StackEditorState.operator or ">=" end,
            setFunc = function(val) Rotations.StackEditorState.operator = val end,
            width = "half",
            default = ">=",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_STACK_TARGET"),
            choices = { HelixLang.L("OPT_STACK_TARGET_PLAYER"), HelixLang.L("OPT_STACK_TARGET_RETICLE") },
            choicesValues = { "player", "reticleover" },
            getFunc = function() return Rotations.StackEditorState.target or "player" end,
            setFunc = function(val) Rotations.StackEditorState.target = val end,
            width = "half",
            default = "player",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_STACK_KIND"),
            choices = { HelixLang.L("OPT_STACK_KIND_BUFF"), HelixLang.L("OPT_STACK_KIND_CRUX") },
            choicesValues = { "BUFF", "CRUX" },
            getFunc = function() return Rotations.StackEditorState.kind or "BUFF" end,
            setFunc = function(val) Rotations.StackEditorState.kind = val end,
            width = "half",
            default = "BUFF",
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_STACK_ONLY"),
            tooltip = HelixLang.L("OPT_STACK_ONLY_TT"),
            getFunc = function() return Rotations.StackEditorState.only == true end,
            setFunc = function(val) Rotations.StackEditorState.only = (val == true) end,
            default = false,
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_SKILLIDS"),
            tooltip = HelixLang.L("OPT_STACK_SKILLIDS_TT"),
            getFunc = function() return Rotations.StackEditorState.skillIdStr or "" end,
            setFunc = function(val) Rotations.StackEditorState.skillIdStr = val or "" end,
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_NOTE"),
            getFunc = function() return Rotations.StackEditorState.note or "" end,
            setFunc = function(val) Rotations.StackEditorState.note = val or "" end,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_SAVE"),
            tooltip = HelixLang.L("BTN_STACK_SAVE_TT"),
            func = function()
                local st = Rotations.StackEditorState
                Rotations.SaveCustomStackRule(st.query, {
                    name = st.name,
                    threshold = st.threshold,
                    operator = st.operator,
                    target = st.target,
                    kind = st.kind,
                    only = st.only,
                    skillIds = ParseSkillIdCsv(st.skillIdStr),
                    note = st.note,
                })
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_DELETE"),
            tooltip = HelixLang.L("BTN_STACK_DELETE_TT"),
            func = function()
                Rotations.DeleteCustomStackRule(Rotations.StackEditorState.query)
            end,
            width = "half",
        },
        {
            type = "description",
            text = HelixLang.L("DESC_STACK_EXPORT"),
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_SEL_ALL"),
            func = function()
                for _, key in ipairs(Rotations.GetStackOverrideAndNewKeys()) do
                    Rotations.StackExportSelection[key] = true
                end
                Rotations.RefreshMenu(false)
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_SEL_CLEAR"),
            func = function()
                Rotations.StackExportSelection = {}
                Rotations.RefreshMenu(false)
            end,
            width = "half",
        },
    }

    local exportPoolSize = Rotations.StackExportPoolSize or 20
    for i = 1, exportPoolSize do
        local expIdx = i
        table.insert(stackControls, {
            type = "checkbox",
            reference = "HelixRotations_StackExportSlot_" .. tostring(expIdx),
            name = "",
            getFunc = function()
                local key = Rotations.StackExportSlotKeys and Rotations.StackExportSlotKeys[expIdx]
                return key ~= nil and (Rotations.StackExportSelection[key] == true) or false
            end,
            setFunc = function(val)
                local key = Rotations.StackExportSlotKeys and Rotations.StackExportSlotKeys[expIdx]
                if key ~= nil then
                    Rotations.StackExportSelection[key] = (val == true)
                end
            end,
        })
    end

    table.insert(stackControls, {
        type = "button",
        name = HelixLang.L("BTN_STACK_EXPORT"),
        tooltip = HelixLang.L("BTN_STACK_EXPORT_TT"),
        func = function()
            Rotations.ExportSelectedStackRules()
        end,
        width = "half",
    })
    table.insert(stackControls, {
        type = "button",
        name = HelixLang.L("BTN_STACK_EXPORT_CLEAR"),
        func = function()
            Rotations.ClearPendingStackExport()
        end,
        width = "half",
    })

    table.insert(options, {
        type = "submenu",
        name = HelixLang.L("SUB_STACKDB"),
        controls = stackControls,
    })

    -- Ausgerüstete Skills (Front-, Back- & Werwolf-Leiste)
    table.insert(options, {
        type = "header",
        name = HelixLang.L("HDR_SKILLS"),
    })
    table.insert(options, {
        type = "description",
        text = HelixLang.L("DESC_SKILLS"),
    })
    table.insert(options, {
        type = "button",
        name = HelixLang.L("BTN_REFRESH_BARS"),
        tooltip = HelixLang.L("BTN_REFRESH_BARS_TT"),
        width = "half",
        func = function()
            Rotations.RefreshHotbarsWithoutWipe()
        end,
    })
    table.insert(options, {
        type = "button",
        name = HelixLang.L("BTN_OVERWRITE_DB"),
        tooltip = HelixLang.L("BTN_OVERWRITE_DB_TT"),
        warning = HelixLang.L("WARN_OVERWRITE_DB"),
        isDangerous = true,
        width = "half",
        func = function()
            Rotations.OverwriteProfileFromDatabase()
        end,
    })

 --    local initialSortedIds = GetSortedSlottedAbilityIds()
    local poolSize = MAX_MENU_SKILLS
    Rotations.skillPoolSize = poolSize
    Rotations.skillSlotIds = {}

    for slotIdx = 1, poolSize do
        local idx = slotIdx
        local refName = "HelixRotations_SkillSubmenuSlot_" .. tostring(idx)
        Rotations.skillSubmenuRefs[refName] = idx

        table.insert(options, {
            type = "submenu",
            name = "",
            reference = refName,
            controls = {
                {
                    type = "description",
                    reference = "HelixRotations_SkillInfoSlot_" .. tostring(idx),
                    text = "",
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_TYPE"),
                    tooltip = HelixLang.L("OPT_SKILL_TYPE_TT"),
                    choices = { "DOT", "SPAM", "EXEC", "HEALING", "PROC", "IGNORE" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.type) or "SPAM"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.type = val end
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_OPENER"),
                    tooltip = HelixLang.L("OPT_SKILL_OPENER_TT"),
                    min = 0, max = 12, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.openerOrder) or 0
                    end,
                    setFunc = function(val)
                        local cfg, id = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.openerOrder = val
                            if id then Rotations.OpenerDone[id] = nil end
                        end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_PRIO"),
                    min = 1, max = 99, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.priority) or 60
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.priority = val end
                    end,
                    width = "half",
                    default = 60,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_DROP"),
                    tooltip = HelixLang.L("OPT_SKILL_DROP_TT"),
                    min = 0, max = 95, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return math.floor(((cfg and cfg.dropHp) or 0) * 100 + 0.5)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.dropHp = val / 100 end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    reference = "HelixRotations_SkillExecSlot_" .. tostring(idx),
                    name = HelixLang.L("OPT_SKILL_EXEC"),
                    tooltip = "",
                    min = 0, max = 95, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.execHpPct) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.execHpPct = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    reference = "HelixRotations_SkillHealSlot_" .. tostring(idx),
                    name = HelixLang.L("OPT_SKILL_HEAL"),
                    tooltip = HelixLang.L("OPT_SKILL_HEAL_TT"),
                    min = 0, max = 95, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.healHpPct) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.healHpPct = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_MIN_RES"),
                    tooltip = HelixLang.L("OPT_SKILL_MIN_RES_TT"),
                    min = 0, max = 95, step = 5,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.minResourcePct) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.minResourcePct = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_DURATION"),
                    tooltip = HelixLang.L("OPT_SKILL_DURATION_TT"),
                    min = 0, max = 60, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.customDuration) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.customDuration = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_CRUX_MODE"),
                    tooltip = HelixLang.L("OPT_SKILL_CRUX_MODE_TT"),
                    choices = {
                        HelixLang.L("OPT_SKILL_CRUX_OFF"),
                        HelixLang.L("OPT_SKILL_CRUX_GE"),
                        HelixLang.L("OPT_SKILL_CRUX_LT"),
                    },
                    choicesValues = { "OFF", "AT_LEAST", "BELOW" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.cruxMode) or "OFF"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.cruxMode = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    default = "OFF",
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_CRUX_STACKS"),
                    tooltip = HelixLang.L("OPT_SKILL_CRUX_STACKS_TT"),
                    min = 1, max = 5, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.cruxStacks) or 3
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.cruxStacks = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.cruxMode or "OFF") == "OFF"
                    end,
                    width = "half",
                    default = 3,
                },
                {
                    type = "checkbox",
                    name = HelixLang.L("OPT_SKILL_CRUX_ONLY"),
                    tooltip = HelixLang.L("OPT_SKILL_CRUX_ONLY_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return cfg ~= nil and (cfg.cruxOnly == true)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.cruxOnly = (val == true)
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.cruxMode or "OFF") == "OFF"
                    end,
                    width = "half",
                    default = false,
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_STACK_MODE"),
                    tooltip = HelixLang.L("OPT_SKILL_STACK_MODE_TT"),
                    choices = {
                        HelixLang.L("OPT_SKILL_STACK_AUTO"),
                        HelixLang.L("OPT_SKILL_STACK_DIS"),
                        HelixLang.L("OPT_SKILL_STACK_P_GE"),
                        HelixLang.L("OPT_SKILL_STACK_P_LT"),
                        HelixLang.L("OPT_SKILL_STACK_T_GE"),
                        HelixLang.L("OPT_SKILL_STACK_T_LT"),
                    },
                    choicesValues = { "AUTO", "DISABLED", "AT_LEAST", "BELOW", "TARGET_AT_LEAST", "TARGET_BELOW" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.stackMode) or "AUTO"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackMode = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    default = "AUTO",
                },
                {
                    type = "slider",
                    reference = "HelixRotations_SkillStackThrSlot_" .. tostring(idx),
                    name = HelixLang.L("OPT_SKILL_STACK_THR"),
                    tooltip = "",
                    min = 0, max = 10, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.stackThreshold) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackThreshold = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.stackMode or "AUTO") == "DISABLED"
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "checkbox",
                    name = HelixLang.L("OPT_SKILL_STACK_ONLY"),
                    tooltip = HelixLang.L("OPT_SKILL_STACK_ONLY_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return cfg ~= nil and (cfg.stackOnly == true)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackOnly = (val == true)
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.stackMode or "AUTO") == "DISABLED"
                    end,
                    width = "half",
                    default = false,
                },
                {
                    type = "editbox",
                    name = HelixLang.L("OPT_SKILL_STACK_BUFF"),
                    tooltip = HelixLang.L("OPT_SKILL_STACK_BUFF_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.stackBuffName) or ""
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackBuffName = val or ""
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.stackMode or "AUTO") == "DISABLED"
                    end,
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_PROC_MODE"),
                    tooltip = HelixLang.L("OPT_SKILL_PROC_MODE_TT"),
                    choices = {
                        HelixLang.L("OPT_SKILL_PROC_OFF"),
                        HelixLang.L("OPT_SKILL_PROC_P_GE"),
                        HelixLang.L("OPT_SKILL_PROC_P_MISS"),
                        HelixLang.L("OPT_SKILL_PROC_T_MISS"),
                    },
                    choicesValues = { "NONE", "PLAYER_BUFF_AT_LEAST", "PLAYER_BUFF_MISSING", "TARGET_DEBUFF_MISSING" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.procMode) or "NONE"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procMode = val end
                    end,
                    default = "NONE",
                },
                {
                    type = "editbox",
                    name = HelixLang.L("OPT_SKILL_PROC_NAME"),
                    tooltip = HelixLang.L("OPT_SKILL_PROC_NAME_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.procBuffName) or ""
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procBuffName = val or "" end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.procMode or "NONE") == "NONE"
                    end,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_PROC_STACKS"),
                    min = 1, max = 10, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.procStacks) or 1
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procStacks = val end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.procMode or "NONE") == "NONE"
                    end,
                    width = "half",
                    default = 1,
                },
                {
                    type = "checkbox",
                    name = HelixLang.L("OPT_SKILL_PROC_ONLY"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return cfg ~= nil and (cfg.procOnly == true)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procOnly = (val == true) end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.procMode or "NONE") == "NONE"
                    end,
                    width = "half",
                    default = false,
                },
            },
        })
    end

    LAM:RegisterOptionControls("HelixRotationsPanel", options)
end

-- === ENDE TEIL 2A ===
-- Rotations.lua (Helix Rotations - TEIL 2B)
-- Direkt nach "-- === ENDE TEIL 2A ===" bis Dateiende einfügen.

-- Opener-Ausgabe & Diagnose
local function PrintOpenerSequence()
    local profile = Rotations.GetCurrentProfile()
    local skills = (profile and profile.skills) or {}
    local entries = {}

    for _, abilityId in ipairs(GetSortedSlottedAbilityIds()) do
        local cfg = skills[abilityId]
        if cfg and cfg.openerOrder and cfg.openerOrder > 0 then
            table.insert(entries, {
                id = abilityId,
                order = cfg.openerOrder,
                priority = cfg.priority or 60,
                skillType = cfg.type or "SPAM",
            })
        end
    end

    if #entries == 0 then
        ChatMsg(HelixLang.L("MSG_OPENER_NONE_CFG"))
        return
    end

    table.sort(entries, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.id < b.id
    end)

    ChatMsg(HelixLang.L("MSG_OPENER_LIST_HDR", Rotations.GetActiveProfileName(), #entries))

    for _, entry in ipairs(entries) do
        local name = Rotations.GetAbilityDisplayName(entry.id)
        local locText = FormatBarAndSlot(entry.id)
        local doneTag = (Rotations.OpenerDone and Rotations.OpenerDone[entry.id])
            and HelixLang.L("MSG_OPENER_DONE")
            or HelixLang.L("MSG_OPENER_PENDING")
        ChatMsg(string.format("  %d. %s (%s) [%s, Prio %d]%s",
            entry.order, name, locText, entry.skillType, entry.priority, doneTag))
    end
end


local function DumpDiagnostics(mode)
    local profile = Rotations.GetCurrentProfile()
    local settings = (profile and profile.settings) or {}
    local skills = (profile and profile.skills) or {}
    local sortedIds = GetSortedSlottedAbilityIds()

    -- 1a. /hrdiag iddump clear -> Löscht den großen ID-Dump wieder aus den SavedVariables
    if mode == "iddump clear" or mode == "idump clear" then
        if Rotations.sv then
            Rotations.sv.idDump = nil
        end
        ChatMsg(HelixLang.L("MSG_IDDUMP_CLEARED"))
        return
    end

    -- 1b. /hrdiag iddump -> Exportiert alle existierenden ESO-Ability-IDs in Rotations.sv.idDump
    if mode == "idump" or mode == "iddump" then
        if not Rotations.sv then
            return
        end

        ChatMsg(HelixLang.L("MSG_IDDUMP_START"))

        local dump = {}
        local count = 0
        local maxScanId = 260000

        for id = 1, maxScanId do
            if not DoesAbilityExist or DoesAbilityExist(id) then
                local rawName = GetAbilityName(id)
                if type(rawName) == "string" and rawName ~= "" then
                    local cleanName = CleanAbilityName(rawName)
                    if cleanName ~= "" then
                        local desc = ""
                        if GetAbilityDescription then
                            local rawDesc = GetAbilityDescription(id)
                            if type(rawDesc) == "string" and rawDesc ~= "" then
                                desc = CleanAbilityTextForParse(rawDesc)
                            end
                        end
                        if desc ~= "" then
                            dump[id] = cleanName .. " | " .. desc
                        else
                            dump[id] = cleanName
                        end
                        count = count + 1
                    end
                end
            end
        end

        Rotations.sv.idDump = dump
        ChatMsg(HelixLang.L("MSG_IDDUMP_DONE", count))
        return
    end

    -- 2. /hrdiag Analyse -> Komplette Analyse mit allen Werten (ohne ID-Dump)
    if mode == "analyse" or mode == "analysis" then
        if #sortedIds == 0 then
            ChatMsg(HelixLang.L("MSG_DIAG_ANALYSE_NONE"))
            return
        end

        ChatMsg(HelixLang.L("MSG_DIAG_ANALYSE_HDR", #sortedIds, tostring(Rotations.GetActiveProfileName())))
        for _, abilityId in ipairs(sortedIds) do
            local cfg = skills[abilityId] or {}
            local name = Rotations.GetAbilityDisplayName(abilityId)
            local lName = LowerText(name)
            local locText = FormatBarAndSlot(abilityId)
            local slots = Rotations.AbilitySlots[abilityId] or {}
            local costBar = slots[BAR_PRIMARY] and BAR_PRIMARY or (slots[BAR_BACKUP] and BAR_BACKUP or BAR_WEREWOLF)
            local costSlot = costBar and slots[costBar] or nil
            local sCost, sPower = GetEffectiveSkillCost(abilityId, costBar, costSlot)
            local costStr = (sCost and sCost > 0 and sPower)
                and string.format("%d%s", sCost, GetPowerTypeShortName(sPower))
                or "-"
            local wFlag = IsWeaponSkill(abilityId, lName) and ",W" or ""
            local opStr = (cfg.openerOrder and cfg.openerOrder > 0) and string.format(",Op:%d", cfg.openerOrder) or ""
            local execStr = (cfg.execHpPct and cfg.execHpPct > 0) and string.format(",Ex:%d%%", cfg.execHpPct) or ""
            local durApi = Rotations.GetAbilityApiDurationMs(abilityId) / 1000
            local durAuto = Rotations.GetAutoDurationSeconds(abilityId)
            local durStr = (durAuto and durAuto > 0)
                and string.format("%.1f/%.1fs", durApi, durAuto)
                or string.format("%.1fs", durApi)
            local stackTag = FormatSkillStackTags(abilityId, cfg, settings, true)

            ChatMsg(string.format("  %s (%s) -> %s P:%d%s%s%s | %s | %s%s",
                name, locText,
                tostring(cfg.type or "SPAM"),
                tonumber(cfg.priority) or 60,
                opStr, execStr, wFlag,
                durStr, costStr, stackTag))
        end
        return
    end

    -- 3. /hrdiag (ohne Parameter) -> Nur kurze System-/Profil-Diagnose
    local oakActive = (Rotations.IsOakensoulEquipped == true)
    local charActive = (Rotations.IsCharacterEnabled and Rotations.IsCharacterEnabled()) and true or false
    local crux = GetCruxStacks(CollectUnitBuffs("player"))
    local curRate = Rotations.GetTargetUpdateIntervalMs and Rotations.GetTargetUpdateIntervalMs() or 100

    ChatMsg(string.format("[Diag] v%s | %s: %s | Rate: %dms | %s: %s | Lang: %s | Oak: %s | Crux: %d | SkillDebug: %s | Skills: %d",
        tostring(Rotations.addonVersionStr),
        HelixLang.L("DIAG_LBL_ACTIVE"),
        tostring(charActive),
        curRate,
        HelixLang.L("DIAG_LBL_PROFILE"),
        tostring(Rotations.GetActiveProfileName()),
        tostring(HelixLang and HelixLang.ActiveLanguage or "?"),
        tostring(oakActive),
        crux,
        tostring(Rotations.skillDebugMode == true),
        #sortedIds))

    if Rotations.BuildStackDBStatusText then
        ChatMsg("[Diag] " .. string.gsub(Rotations.BuildStackDBStatusText(), "\n", " | "))
    end
end





-- Slash-Befehle (zentral unter /hr <unterbefehl>)
local function PrintSlashHelp()
    ChatMsg(HelixLang.L("HELP_HDR"))
    ChatMsg("  /hr - " .. HelixLang.L("HELP_CMD_MENU"))
    ChatMsg("  /hr ? | /hr help | /hr hilfe - " .. HelixLang.L("HELP_CMD_HELP"))
    ChatMsg("  /hr on | /hr off (an | aus) - " .. HelixLang.L("HELP_CMD_ONOFF"))
    ChatMsg("  /hr habuild [on|off] | /hr ha - " .. HelixLang.L("HELP_CMD_HABUILD"))
    ChatMsg("  /hr lock | /hr unlock - " .. HelixLang.L("HELP_CMD_LOCK"))
    ChatMsg("  /hr test - " .. HelixLang.L("HELP_CMD_TEST"))
    ChatMsg("  /hr scan - " .. HelixLang.L("HELP_CMD_SCAN"))
    ChatMsg("  /hr reset - " .. HelixLang.L("HELP_CMD_RESET"))
    ChatMsg("  /hr opener [reset|clear] - " .. HelixLang.L("HELP_CMD_OPENER"))
    ChatMsg("  /hr stacks [ID/Name] - " .. HelixLang.L("HELP_CMD_STACKS"))
    ChatMsg("  /hr buffs [player|p|target|t|ziel|Filter] - " .. HelixLang.L("HELP_CMD_BUFFS"))
    ChatMsg("  /hr diag - " .. HelixLang.L("HELP_CMD_DIAG"))
    ChatMsg("  /hr diag analyse | analysis - " .. HelixLang.L("HELP_CMD_DIAG_ANALYSE"))
    ChatMsg("  /hr diag iddump | idump [clear] - " .. HelixLang.L("HELP_CMD_DIAG_IDDUMP"))
    ChatMsg("  /hr debug | /hr skilldebug - " .. HelixLang.L("HELP_CMD_DEBUG"))
end


local function RegisterSlashCommands()
    SLASH_COMMANDS["/hr"] = function(rawInput)
        local input = Trim(rawInput or "")
        local sub, rest = input:match("^(%S+)%s*(.-)$")
        sub = LowerText(sub or "")
        rest = Trim(rest or "")

        -- /hr (ohne Parameter) -> Menü öffnen
        if sub == "" then
            local LAM = LibAddonMenu2
            if LAM and Rotations.panel then
                LAM:OpenToPanel(Rotations.panel)
            else
                ChatMsg(HelixLang.L("MSG_NO_LAM"))
            end
            return
        end

        -- /hr ? oder /hr help -> Befehlsübersicht im Chat
        if sub == "?" or sub == "help" or sub == "hilfe" then
            PrintSlashHelp()
            return
        end

        -- /hr on / /hr off
        if sub == "on" or sub == "an" then
            Rotations.SetCharacterEnabled(true, false)
            return
        end
        if sub == "off" or sub == "aus" then
            Rotations.SetCharacterEnabled(false, false)
            return
        end

        -- /hr habuild [on|off]
        if sub == "habuild" or sub == "ha" then
            local profile = Rotations.GetCurrentProfile()
            local arg = LowerText(rest)
            local newState
            if arg == "on" or arg == "an" or arg == "1" then
                newState = true
            elseif arg == "off" or arg == "aus" or arg == "0" then
                newState = false
            else
                newState = not (profile.settings.haBuildMode == true)
            end
            profile.settings.haBuildMode = newState
            Rotations.ApplyUI()
            Rotations.RefreshMenu(false)
            if newState then
                ChatMsg(HelixLang.L("MSG_HA_BUILD_ON", Rotations.GetActiveProfileName()))
            else
                ChatMsg(HelixLang.L("MSG_HA_BUILD_OFF", Rotations.GetActiveProfileName()))
            end
            return
        end


        -- /hr lock
        if sub == "lock" or sub == "unlock" then
            Rotations.sv.ui.unlocked = not Rotations.sv.ui.unlocked
            Rotations.ApplyUI()
            Rotations.RefreshMenu(false)
            if Rotations.sv.ui.unlocked then
                ChatMsg(HelixLang.L("MSG_POS_UNLOCKED"))
            else
                ChatMsg(HelixLang.L("MSG_POS_LOCKED"))
            end
            return
        end

        -- /hr test
        if sub == "test" then
            Rotations.testMode = not Rotations.testMode
            Rotations.ApplyUI()
            Rotations.RefreshMenu(false)
            if Rotations.testMode then
                ChatMsg(HelixLang.L("MSG_TEST_ON"))
            else
                ChatMsg(HelixLang.L("MSG_TEST_OFF"))
            end
            return
        end

        -- /hr debug (ehemals /hrskilldebug)
        if sub == "debug" or sub == "skilldebug" then
            Rotations.skillDebugMode = not Rotations.skillDebugMode
            Rotations.RefreshMenu(true)
            if Rotations.skillDebugMode then
                ChatMsg(HelixLang.L("MSG_SKILLDEBUG_ON"))
            else
                ChatMsg(HelixLang.L("MSG_SKILLDEBUG_OFF"))
            end
            return
        end

        -- /hr reset
        if sub == "reset" then
            Rotations.sv.ui.point = CENTER
            Rotations.sv.ui.relPoint = CENTER
            Rotations.sv.ui.offsetX = 0
            Rotations.sv.ui.offsetY = 150
            Rotations.ApplyUI()
            ChatMsg(HelixLang.L("MSG_RESET_DONE"))
            return
        end

        -- /hr opener [reset]
        if sub == "opener" then
            local cmd = LowerText(rest)
            if cmd == "reset" or cmd == "clear" then
                Rotations.OpenerDone = {}
                ChatMsg(HelixLang.L("MSG_OPENER_RESET", Rotations.GetActiveProfileName()))
                return
            end
            PrintOpenerSequence()
            return
        end

        -- /hr buffs [player|target|filter]
        if sub == "buffs" then
            local arg = LowerText(rest)
            local filter = ""
            local showPlayer, showTarget = true, true
            if arg == "player" or arg == "p" then
                showTarget = false
            elseif arg == "target" or arg == "t" or arg == "ziel" then
                showPlayer = false
            elseif arg ~= "" then
                filter = arg
            end

            local now = GetNowSeconds()

            local function DumpUnitBuffs(unitTag, label)
                if unitTag == "reticleover" and (not DoesUnitExist or not DoesUnitExist(unitTag)) then
                    ChatMsg(HelixLang.L("MSG_BUFFS_NO_TARGET", label))
                    return
                end
                local count = GetNumBuffs(unitTag) or 0
                local shown = 0
                local matched = 0
                local filterStr = (filter ~= "") and HelixLang.L("MSG_BUFFS_FILTER", filter) or ""
                ChatMsg(HelixLang.L("MSG_BUFFS_HDR", label, count, filterStr))
                for i = 1, count do
                    local buffName, _, timeEnding, _, stackCount, _, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo(unitTag, i)
                    local cleanName = CleanAbilityName(buffName or "")
                    local lBuff = LowerText(cleanName)
                    local match = (filter == "")
                        or (string.find(lBuff, filter, 1, true) ~= nil)
                        or (tostring(abilityId) == filter)
                    if match then
                        matched = matched + 1
                        if shown < 25 then
                            local rem = (timeEnding and timeEnding > now) and (timeEnding - now) or 0
                            local pFlag = castByPlayer and " [P]" or ""
                            ChatMsg(string.format("  [%d] %s | St:%d | %.1fs%s",
                                tonumber(abilityId) or 0, cleanName, tonumber(stackCount) or 0, rem, pFlag))
                            shown = shown + 1
                        end
                    end
                end
                if matched == 0 then
                    ChatMsg(HelixLang.L("MSG_BUFFS_NONE"))
                elseif matched > shown then
                    ChatMsg(HelixLang.L("MSG_BUFFS_MORE", matched - shown))
                end
            end

            if showPlayer then
                DumpUnitBuffs("player", "player")
            end
            if showTarget then
                DumpUnitBuffs("reticleover", "reticleover")
            end
            return
        end

        -- /hr stacks [ID/Name]
        if sub == "stacks" then
            if rest ~= "" then
                ChatMsg(Rotations.GetStackRuleLiveStatusText(rest))
                return
            end

            ChatMsg(Rotations.BuildStackDBStatusText())
            local keys = {}
            for key in pairs(Rotations.EffectiveStackRules or {}) do
                table.insert(keys, key)
            end
            table.sort(keys, CompareStackKeys)


            local shown = 0
            for _, key in ipairs(keys) do
                if shown < 20 then
                    local rule = Rotations.EffectiveStackRules[key]
                    local src = Rotations.StackRuleSources[key] or "default"
                    local srcTag = (src == "override") and "OV" or ((src == "new") and "NEW" or "DB")
                    ChatMsg(string.format("  [%s] %s - %s (%s %d, %s%s)",
                        srcTag,
                        FormatStackRuleKey(key),
                        tostring(rule and rule.name or key),
                        tostring(rule and rule.operator or ">="),
                        tonumber(rule and rule.threshold) or 1,
                        tostring(rule and rule.target or "player"),
                        (rule and rule.only) and ", !" or ""))
                    shown = shown + 1
                end
            end
            if #keys > shown then
                ChatMsg(HelixLang.L("MSG_STACKS_MORE", #keys - shown))
            end
            return
        end

        -- /hr scan
        if sub == "scan" then
            Rotations.ScanHotbars()
            local count, wwCount, craftedCount = 0, 0, 0
            for abilityId in pairs(Rotations.SlottedAbilities) do
                count = count + 1
                local bars = Rotations.AbilityBars[abilityId] or {}
                if bars[BAR_WEREWOLF] then
                    wwCount = wwCount + 1
                end
                local meta = Rotations.AbilityMeta[abilityId]
                if meta and meta.isCrafted then
                    craftedCount = craftedCount + 1
                end
            end
            local extras = {}
            if wwCount > 0 then table.insert(extras, HelixLang.L("MSG_SCAN_EXTRA_WW", wwCount)) end
            if craftedCount > 0 then table.insert(extras, HelixLang.L("MSG_SCAN_EXTRA_CRAFTED", craftedCount)) end
            local extraText = (#extras > 0) and (HelixLang.L("MSG_SCAN_INCL") .. table.concat(extras, ", ")) or ""
            ChatMsg(HelixLang.L("MSG_SCAN_SUMMARY", count, extraText, Rotations.GetActiveProfileName()))
            return
        end

        -- /hr diag [analyse | iddump | iddump clear]
        if sub == "diag" then
            DumpDiagnostics(LowerText(rest))
            return
        end

        -- Unbekannter Unterbefehl -> Hilfe anzeigen
        ChatMsg(HelixLang.L("HELP_UNKNOWN", sub))
        PrintSlashHelp()
    end
end


-- Initialisierung & Events
function Rotations:Initialize()
    BuildDefaultLookups()
    BuildLAActionResults()
    BuildDotCastActionResults()
    Rotations.sv = ZO_SavedVars:NewAccountWide("HelixRotationsSavedVars", Rotations.version, nil, defaultSavedVars)
    EnsureSavedVarsIntegrity()
    Rotations.LoadDefaultStackRules()
    Rotations.CleanupIdenticalStackOverrides(true)
    Rotations.RebuildEffectiveStackRules()

    RegisterSlashCommands()

    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_ACTION_SLOT_ABILITY_USED, self.OnActionSlotAbilityUsed)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_PLAYER_ACTIVATED, function()
        Rotations.UpdateOakensoulState()
        Rotations.ScanHotbars()
        Rotations.ApplyUI()
        if not Rotations.menuBuilt then
            Rotations.BuildMenu()
        end
    end)

    -- Eichenseelenring-Überwachung (nur Ring-Slots in BAG_WORN)
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE ~= nil then
        EVENT_MANAGER:RegisterForEvent(self.name .. "_OakensoulSlot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bagId, slotId)
            if slotId == nil or slotId == EQUIP_SLOT_RING1 or slotId == EQUIP_SLOT_RING2 then
                local prev = Rotations.IsOakensoulEquipped
                local curr = Rotations.UpdateOakensoulState()
                if prev ~= curr and (Rotations.sv.ui.unlocked or Rotations.testMode) then
                    Rotations.ShowPreview()
                end
            end
        end)
        if REGISTER_FILTER_BAG_ID ~= nil and BAG_WORN ~= nil then
            EVENT_MANAGER:AddFilterForEvent(self.name .. "_OakensoulSlot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
        end
    end

    -- Light-Attack-Weaving- & DoT-Cast-Erkennung (Combat Event vom Spieler)
    if EVENT_COMBAT_EVENT ~= nil then
        EVENT_MANAGER:RegisterForEvent(self.name .. "_LAEvent", EVENT_COMBAT_EVENT, OnLACombatEvent)
        if REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE ~= nil and COMBAT_UNIT_TYPE_PLAYER ~= nil then
            EVENT_MANAGER:AddFilterForEvent(self.name .. "_LAEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        end
        if REGISTER_FILTER_IS_ERROR ~= nil then
            EVENT_MANAGER:AddFilterForEvent(self.name .. "_LAEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
        end
        EVENT_MANAGER:RegisterForEvent(self.name .. "_DotCastEvent", EVENT_COMBAT_EVENT, OnDotCastCombatEvent)
        if REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE ~= nil and COMBAT_UNIT_TYPE_PLAYER ~= nil then
            EVENT_MANAGER:AddFilterForEvent(self.name .. "_DotCastEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        end
        if REGISTER_FILTER_IS_ERROR ~= nil then
            EVENT_MANAGER:AddFilterForEvent(self.name .. "_DotCastEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
        end
    end

    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, function()
        Rotations.ScheduleScan()
    end)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, function()
        Rotations.ScheduleScan()
    end)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, function()
        Rotations.ChannelEndTime = 0
        Rotations.UpdateOakensoulState()
        Rotations.ScheduleScan()
    end)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_ACTION_SLOT_UPDATED, function(_, slotIndex)
        if slotIndex and slotIndex >= MIN_SLOT and slotIndex <= MAX_SLOT then
            Rotations.ScheduleScan()
        end
    end)
    if EVENT_WEREWOLF_STATE_CHANGED then
        EVENT_MANAGER:RegisterForEvent(self.name, EVENT_WEREWOLF_STATE_CHANGED, function()
            Rotations.ScheduleScan()
        end)
    end
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        local now = GetNowSeconds()
        if inCombat then
            if not Rotations.InCombat and (now - (Rotations.LastCombatLeaveTime or 0)) >= 2.0 then
                Rotations.OpenerDone = {}
            end
            Rotations.InCombat = true
        else
            Rotations.InCombat = false
            Rotations.LastCombatLeaveTime = now
            Rotations.LAWeavedThisGcd = false
            Rotations.ChannelEndTime = 0
        end
        Rotations.RegisterUpdateLoop()
    end)

    if EVENT_GROUP_MEMBER_JOINED ~= nil then
        EVENT_MANAGER:RegisterForEvent(self.name .. "_GrpJoin", EVENT_GROUP_MEMBER_JOINED, function()
            Rotations.RegisterUpdateLoop()
        end)
    end
    if EVENT_GROUP_MEMBER_LEFT ~= nil then
        EVENT_MANAGER:RegisterForEvent(self.name .. "_GrpLeft", EVENT_GROUP_MEMBER_LEFT, function()
            Rotations.RegisterUpdateLoop()
        end)
    end
    if EVENT_UNIT_CREATED ~= nil then
        EVENT_MANAGER:RegisterForEvent(self.name .. "_GrpUnit", EVENT_UNIT_CREATED, function(_, unitTag)
            if type(unitTag) == "string" and string.sub(unitTag, 1, 5) == "group" then
                Rotations.RegisterUpdateLoop()
            end
        end)
    end

    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_PLAYER_DEAD, function()
        for abilityId in pairs(Rotations.AbilityTimers) do
            Rotations.AbilityTimers[abilityId] = 0
        end
        Rotations.AbilityTimersByKey = {}
        Rotations.LastCastTime = {}
        Rotations.LastSlotPressTime = 0
        Rotations.LastSlotPressNum = nil
        Rotations.LastSlotPressConfirmed = false
        Rotations.OpenerDone = {}
        Rotations.LAWeavedThisGcd = false
        Rotations.ChannelEndTime = 0
        Rotations.InCombat = false
    end)

    Rotations.RegisterUpdateLoop()
    EVENT_MANAGER:UnregisterForEvent(self.name, EVENT_ADD_ON_LOADED)
end

function Rotations.OnAddOnLoaded(_, addonName)
    if addonName == Rotations.name then
        Rotations:Initialize()
    end
end

EVENT_MANAGER:RegisterForEvent(Rotations.name, EVENT_ADD_ON_LOADED, Rotations.OnAddOnLoaded)
