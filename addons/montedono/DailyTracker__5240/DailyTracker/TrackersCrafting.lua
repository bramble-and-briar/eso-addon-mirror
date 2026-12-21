-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- TrackersCrafting.lua: Skill lines & passives, certifications & unlocks, crafting leveled,
-- trait research, research scroll bag/bank scanner, and Primary Home Grand Master Set Stations.

local DT = DailyTracker
local Trackers = DT.Trackers
local I = Trackers._internal

local SafeLower = I.SafeLower
local NotifyUI = I.NotifyUI
local SHADOWY_SUPPLIER_ABILITY_ID = I.SHADOWY_SUPPLIER_ABILITY_ID

--------------------------------------------------------------------------------
-- Skill Lines, Passives, Certifications, Unlocks
--------------------------------------------------------------------------------

-- Verified ESO skillLineIds (SuperStar/LibSkillsFactory) with English name fallback
local SKILL_TARGETS = {
    { key = "excavation",       skillType = SKILL_TYPE_WORLD, skillLineId = 157, nameMatch = "excavation",       maxRank = 10 },
    { key = "scrying",          skillType = SKILL_TYPE_WORLD, skillLineId = 155, nameMatch = "scrying",          maxRank = 10 },
    { key = "legerdemain",      skillType = SKILL_TYPE_WORLD, skillLineId = 111, nameMatch = "legerdemain",      maxRank = 20 },
    { key = "dark_brotherhood", skillType = SKILL_TYPE_GUILD, skillLineId = 118, nameMatch = "dark brotherhood", maxRank = 12 },
    { key = "fighters",         skillType = SKILL_TYPE_GUILD, skillLineId = 45,  nameMatch = "fighters guild",   maxRank = 10 },
    { key = "mages",            skillType = SKILL_TYPE_GUILD, skillLineId = 44,  nameMatch = "mages guild",      maxRank = 10 },
    { key = "psijic",           skillType = SKILL_TYPE_GUILD, skillLineId = 130, nameMatch = "psijic order",     maxRank = 10 },
    { key = "thieves",          skillType = SKILL_TYPE_GUILD, skillLineId = 117, nameMatch = "thieves guild",    maxRank = 12 },
    { key = "undaunted",        skillType = SKILL_TYPE_GUILD, skillLineId = 55,  nameMatch = "undaunted",        maxRank = 10 },
    { key = "assault",          skillType = SKILL_TYPE_AVA,   skillLineId = 48,  nameMatch = "assault",          maxRank = 10 },
    { key = "support",          skillType = SKILL_TYPE_AVA,   skillLineId = 67,  nameMatch = "support",          maxRank = 10 },
}
I.SKILL_TARGETS = SKILL_TARGETS

-- Precomputed once at module load to avoid per-snapshot table churn
local SKILL_TARGETS_BY_TYPE = {}
for _, target in ipairs(SKILL_TARGETS) do
    SKILL_TARGETS_BY_TYPE[target.skillType] = SKILL_TARGETS_BY_TYPE[target.skillType] or {}
    table.insert(SKILL_TARGETS_BY_TYPE[target.skillType], target)
end

-- Verified crafting skillLineIds and rank-1 Hireling abilityIds (LibSkillsFactory)
local HIRELING_TRADES = {
    { key = "blacksmithing", craftingType = CRAFTING_TYPE_BLACKSMITHING, skillLineId = 79, abilityId = 48169, lineMatch = "blacksmithing" },
    { key = "clothing",      craftingType = CRAFTING_TYPE_CLOTHIER,      skillLineId = 81, abilityId = 48199, lineMatch = "clothing" },
    { key = "woodworking",   craftingType = CRAFTING_TYPE_WOODWORKING,   skillLineId = 80, abilityId = 48184, lineMatch = "woodworking" },
    { key = "enchanting",    craftingType = CRAFTING_TYPE_ENCHANTING,    skillLineId = 78, abilityId = 46770, lineMatch = "enchanting" },
    { key = "provisioning",  craftingType = CRAFTING_TYPE_PROVISIONING,  skillLineId = 76, abilityId = 44634, lineMatch = "provisioning" },
}
I.HIRELING_TRADES = HIRELING_TRADES

-- Returns scalar values (no throwaway table allocation per skill line)
local function SafeReadSkillLine(skillType, skillLineIndex)
    local skillLineId = (GetSkillLineId and GetSkillLineId(skillType, skillLineIndex)) or 0
    local zoData = SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER:GetSkillLineDataByIndices(skillType, skillLineIndex)
    local rawName = (skillLineId > 0 and GetSkillLineNameById and GetSkillLineNameById(skillLineId))
        or (zoData and zoData.GetName and zoData:GetName())
        or ""

    local rank = 0
    local isActive = true
    local discovered = false
    local isClassMastery = false

    if GetSkillLineDynamicInfo then
        local dynRank, _, dynActive, dynDiscovered, _, _, dynIsClassMastery = GetSkillLineDynamicInfo(skillType, skillLineIndex)
        rank = dynRank or 0
        if dynActive ~= nil then isActive = dynActive end
        if dynDiscovered ~= nil then discovered = dynDiscovered end
        if dynIsClassMastery ~= nil then isClassMastery = dynIsClassMastery end
    elseif zoData then
        rank = (zoData.GetCurrentRank and zoData:GetCurrentRank()) or 0
        isActive = (zoData.IsActive and zoData:IsActive()) == true
        discovered = (zoData.IsDiscovered and zoData:IsDiscovered()) == true
    end

    if not isClassMastery and zoData and zoData.IsClassMastery and zoData:IsClassMastery() then
        isClassMastery = true
    end

    local lastXP, nextXP, currentXP = 0, 0, 0
    if GetSkillLineXPInfo then
        lastXP, nextXP, currentXP = GetSkillLineXPInfo(skillType, skillLineIndex)
    end

    return skillLineId, rawName, rank or 0, discovered == true, isActive == true, isClassMastery == true, lastXP or 0, nextXP or 0, currentXP or 0, zoData
end

local function CheckPassivePurchasedById(abilityId)
    if not abilityId or not GetSpecificSkillAbilityKeysByAbilityId then
        return nil, 0
    end
    local sType, sLine, sIdx = GetSpecificSkillAbilityKeysByAbilityId(abilityId)
    if not sType or not sLine or not sIdx or sType == 0 or sLine == 0 or sIdx == 0 then
        return nil, 0
    end
    local _, _, _, passive, _, purchased, _, aRank = GetSkillAbilityInfo(sType, sLine, sIdx)
    if passive and purchased then
        local rank = aRank or 0
        if rank <= 0 and GetSkillAbilityUpgradeInfo then
            local curRank = GetSkillAbilityUpgradeInfo(sType, sLine, sIdx)
            if curRank and curRank > 0 then
                rank = curRank
            end
        end
        return true, math.max(1, rank)
    end
    return false, 0
end

local function SnapshotSkillLinesAndPassives(charRec)
    -- Do not overwrite real character skills/passives/hirelings with Cyrodiil Vengeance PvP templates
    if IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset() then
        return
    end

    local skills = charRec.skills
    skills.classLines = {}
    skills.subclasses = {}
    skills.classMasteryUnlocked = false
    skills.lines = skills.lines or {}

    local playerClassId = GetUnitClassId("player")
    local numClassLines = GetNumSkillLines(SKILL_TYPE_CLASS)
    local allNativeMaxed = true
    local nativeCount = 0

    for idx = 1, numClassLines do
        local id, rawName, rank, discovered, isActive, isClassMastery, lastXP, nextXP, _, zoData = SafeReadSkillLine(SKILL_TYPE_CLASS, idx)
        local lineClassId = (GetSkillLineClassId and GetSkillLineClassId(SKILL_TYPE_CLASS, idx))
            or (zoData and zoData.GetClassId and zoData:GetClassId())
            or 0

        -- Skip Update 50 Class Mastery lines and Vengeance PvP lines (classId == 0 or non-leveling 0/0 XP below rank 50)
        local isVengeanceLine = (lastXP == 0 and nextXP == 0 and rank < 50)
        if not isClassMastery and not isVengeanceLine and lineClassId > 0 then
            local isNative = (lineClassId == playerClassId)
            -- Per-character maxed check strictly uses this character's rank >= 50
            -- (ZO_ClassSkillLineData:HasMastery() is account-wide and would mark Lv1 alts "MAX")
            local charMaxed = (rank >= 50)

            if isNative and nativeCount < 3 then
                nativeCount = nativeCount + 1
                table.insert(skills.classLines, {
                    id = id,
                    name = zo_strformat("<<1>>", rawName or ""),
                    rank = rank,
                    maxRank = 50,
                    mastered = charMaxed,
                })
                if not charMaxed then
                    allNativeMaxed = false
                end
            elseif not isNative and isActive and discovered then
                table.insert(skills.subclasses, {
                    id = id,
                    name = zo_strformat("<<1>>", rawName or ""),
                    rank = rank,
                    mastered = charMaxed,
                })
            end
        end
    end

    if nativeCount >= 3 and allNativeMaxed then
        skills.classMasteryUnlocked = true
    end

    -- Primary Shadowy Supplier passive check by stable abilityId (1-rank passive; never gate on aRank > 0)
    local shadowyById = CheckPassivePurchasedById(SHADOWY_SUPPLIER_ABILITY_ID)
    local shadowyUnlocked = (shadowyById == true)

    -- Named Guild / World / AvA skill lines (match strictly by verified skillLineId when id > 0 so
    -- Update 46-50 Vengeance PvP duplicate lines — Vengeance Fighters/Mages/Assault/Support —
    -- cannot match the name fallback and overwrite the real skill lines).
    local matchedById = {}
    for skillType, targets in pairs(SKILL_TARGETS_BY_TYPE) do
        local count = GetNumSkillLines(skillType)
        for idx = 1, count do
            local id, rawName, rank, discovered, _, _, lastXP, nextXP = SafeReadSkillLine(skillType, idx)
            local lower = nil
            for _, target in ipairs(targets) do
                local matched = false
                if target.skillLineId and id > 0 then
                    matched = (id == target.skillLineId)
                    if matched then
                        matchedById[target.key] = true
                    end
                elseif not matchedById[target.key] then
                    local isVengeanceLine = (lastXP == 0 and nextXP == 0 and rank < target.maxRank)
                    if not isVengeanceLine then
                        if not lower then
                            lower = SafeLower(zo_strformat("<<1>>", rawName or ""))
                        end
                        if not lower:find("vengeance", 1, true) and lower:find(target.nameMatch, 1, true) then
                            matched = true
                        end
                    end
                end
                if matched then
                    local maxed = discovered and (rank >= target.maxRank or (nextXP == 0 and rank > 1))
                    skills.lines[target.key] = {
                        discovered = discovered,
                        rank = rank,
                        maxRank = target.maxRank,
                        maxed = maxed,
                    }

                    -- Fallback Shadowy Supplier check via Dark Brotherhood passive list if ID lookup returned nil
                    if target.key == "dark_brotherhood" and discovered and shadowyById == nil then
                        local numAbilities = GetNumSkillAbilities(skillType, idx)
                        for aIdx = 1, numAbilities do
                            local aName, _, _, passive, _, purchased = GetSkillAbilityInfo(skillType, idx, aIdx)
                            if passive and purchased then
                                local aLower = (aName or ""):lower()
                                if aLower:find("shadowy supplier", 1, true) then
                                    shadowyUnlocked = true
                                    break
                                end
                            end
                        end
                    end
                    break
                end
            end
        end
    end

    -- Directly reflect current passive state so Armory/skill respecs clear it accurately
    charRec.unlocks.shadowySupplier = shadowyUnlocked

    -- Check Crafting Hireling passives (used for hireling email inference)
    charRec.hirelings = {}
    local unresolvedTrades = {}
    for _, trade in ipairs(HIRELING_TRADES) do
        local purchased, rank = CheckPassivePurchasedById(trade.abilityId)
        if purchased ~= nil then
            charRec.hirelings[trade.key] = purchased and rank or 0
        else
            table.insert(unresolvedTrades, trade)
        end
    end

    -- Fallback by skillLineId / name match only if abilityId lookup returned nil
    if #unresolvedTrades > 0 then
        local numTrade = GetNumSkillLines(SKILL_TYPE_TRADESKILL)
        for idx = 1, numTrade do
            local id, rawName = SafeReadSkillLine(SKILL_TYPE_TRADESKILL, idx)
            local lower = nil
            for _, trade in ipairs(unresolvedTrades) do
                local matched = false
                if trade.skillLineId and id > 0 then
                    matched = (id == trade.skillLineId)
                else
                    if not lower then
                        lower = SafeLower(zo_strformat("<<1>>", rawName or ""))
                    end
                    matched = (lower:find(trade.lineMatch, 1, true) ~= nil)
                end
                if matched then
                    local hireRank = 0
                    local numAbilities = GetNumSkillAbilities(SKILL_TYPE_TRADESKILL, idx)
                    for aIdx = 1, numAbilities do
                        local aName, _, _, passive, _, purchased, _, aRank = GetSkillAbilityInfo(SKILL_TYPE_TRADESKILL, idx, aIdx)
                        if passive and purchased then
                            local aLower = (aName or ""):lower()
                            if aLower:find("hireling", 1, true) then
                                hireRank = math.max(hireRank, math.max(1, aRank or 1))
                            end
                        end
                    end
                    charRec.hirelings[trade.key] = hireRank
                    break
                end
            end
        end
    end
end
I.SnapshotSkillLinesAndPassives = SnapshotSkillLinesAndPassives

local function HasCompletedAnyQuest(questIdOrList)
    if not HasCompletedQuest then return false end
    if type(questIdOrList) == "table" then
        for _, qid in ipairs(questIdOrList) do
            if HasCompletedQuest(qid) then
                return true
            end
        end
        return false
    elseif type(questIdOrList) == "number" then
        return HasCompletedQuest(questIdOrList) == true
    end
    return false
end

local function SnapshotCertificationsAndUnlocks(charRec)
    local certMap = charRec.crafting.certified or {}
    for craftKey, questSpec in pairs(DT.QuestCatalog.CRAFT_CERT_QUESTS) do
        if HasCompletedAnyQuest(questSpec) then
            certMap[craftKey] = true
        end
    end
    charRec.crafting.certified = certMap
    charRec.crafting.certifiedCount = I.CountCertified(certMap)

    for unlockKey, questIds in pairs(DT.QuestCatalog.UNLOCK_QUESTS) do
        if not charRec.unlocks[unlockKey] and HasCompletedAnyQuest(questIds) then
            charRec.unlocks[unlockKey] = true
        end
    end

    local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)

    -- Propagate Tales of Tribute unlock account-wide once any character on this account has unlocked it
    if acctRec and charRec.unlocks.talesOfTribute then
        acctRec.talesOfTributeUnlocked = true
    end

    -- Check Dragonguard Operative achievement (2612) per character (non-latching so progress X/30
    -- and eligibility stay accurate per character without ever clearing account-wide daily completion).
    local isComplete, numCompleted, numRequired = I.QueryDragonguardOperativeStatus()
    I.ApplyDragonguardOperativeStatus(charRec, isComplete, numCompleted, numRequired)
end
I.SnapshotCertificationsAndUnlocks = SnapshotCertificationsAndUnlocks

--------------------------------------------------------------------------------
-- Crafting Leveled (BCWJAEP), Trait Research, Research Scrolls,
-- and Primary Home Grand Master Set Stations
--------------------------------------------------------------------------------

local CRAFT_LEVEL_SPECS = {
    { key = "blacksmithing", craftType = CRAFTING_TYPE_BLACKSMITHING,   bonus = NON_COMBAT_BONUS_BLACKSMITHING_LEVEL,   maxPassive = 10 },
    { key = "clothing",      craftType = CRAFTING_TYPE_CLOTHIER,        bonus = NON_COMBAT_BONUS_CLOTHIER_LEVEL,        maxPassive = 10 },
    { key = "woodworking",   craftType = CRAFTING_TYPE_WOODWORKING,     bonus = NON_COMBAT_BONUS_WOODWORKING_LEVEL,     maxPassive = 10 },
    { key = "jewelry",       craftType = CRAFTING_TYPE_JEWELRYCRAFTING, bonus = NON_COMBAT_BONUS_JEWELRYCRAFTING_LEVEL, maxPassive = 5  },
    { key = "alchemy",       craftType = CRAFTING_TYPE_ALCHEMY,         bonus = NON_COMBAT_BONUS_ALCHEMY_LEVEL,         maxPassive = 8  },
    { key = "enchanting",    craftType = CRAFTING_TYPE_ENCHANTING,      bonus = NON_COMBAT_BONUS_ENCHANTING_LEVEL,      maxPassive = 10 },
    { key = "provisioning",  craftType = CRAFTING_TYPE_PROVISIONING,    bonus = NON_COMBAT_BONUS_PROVISIONING_LEVEL,    maxPassive = 6  },
}

local RESEARCH_CRAFTS = {
    { key = "blacksmithing", short = "B", craftType = CRAFTING_TYPE_BLACKSMITHING   },
    { key = "clothing",      short = "C", craftType = CRAFTING_TYPE_CLOTHIER        },
    { key = "woodworking",   short = "W", craftType = CRAFTING_TYPE_WOODWORKING     },
    { key = "jewelry",       short = "J", craftType = CRAFTING_TYPE_JEWELRYCRAFTING },
}

local CRAFT_TYPE_TO_STATION_KEY = {
    [CRAFTING_TYPE_BLACKSMITHING]   = "blacksmithing",
    [CRAFTING_TYPE_CLOTHIER]        = "clothing",
    [CRAFTING_TYPE_WOODWORKING]     = "woodworking",
    [CRAFTING_TYPE_JEWELRYCRAFTING] = "jewelry",
}

local primaryHomeStationsRegistered = false

local function SnapshotCraftingLeveled(charRec)
    if IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset() then
        return
    end
    if not GetCraftingSkillLineIndices or not GetSkillLineInfo then return end
    charRec.craftingLeveled = charRec.craftingLeveled or {}
    for _, spec in ipairs(CRAFT_LEVEL_SPECS) do
        local skillType, skillIdx = GetCraftingSkillLineIndices(spec.craftType)
        local rank = 0
        if skillType and skillIdx and skillIdx > 0 then
            local _, r = GetSkillLineInfo(skillType, skillIdx)
            rank = r or 0
        end
        local passive = (spec.bonus and GetNonCombatBonus and GetNonCombatBonus(spec.bonus)) or 0
        charRec.craftingLeveled[spec.key] = {
            rank = rank,
            passive = passive,
            maxPassive = spec.maxPassive,
            skillMaxed = (rank >= 50),
            fullyLeveled = (rank >= 50) and (passive >= spec.maxPassive),
        }
    end
end
I.SnapshotCraftingLeveled = SnapshotCraftingLeveled

local OPTIONAL_TRAIT_TYPE_TO_KEY = {}
if ITEM_TRAIT_TYPE_ARMOR_NIRNHONED ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_ARMOR_NIRNHONED] = "nirnhoned" end
if ITEM_TRAIT_TYPE_WEAPON_NIRNHONED ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_WEAPON_NIRNHONED] = "nirnhoned" end
if ITEM_TRAIT_TYPE_JEWELRY_TRIUNE ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_JEWELRY_TRIUNE] = "triune" end
if ITEM_TRAIT_TYPE_JEWELRY_SWIFT ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_JEWELRY_SWIFT] = "swift" end
if ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE] = "protective" end
if ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY] = "bloodthirsty" end
if ITEM_TRAIT_TYPE_JEWELRY_HARMONY ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_JEWELRY_HARMONY] = "harmony" end
if ITEM_TRAIT_TYPE_JEWELRY_INFUSED ~= nil then OPTIONAL_TRAIT_TYPE_TO_KEY[ITEM_TRAIT_TYPE_JEWELRY_INFUSED] = "infused" end

local function GetOptionalTraitKey(traitType)
    return traitType and OPTIONAL_TRAIT_TYPE_TO_KEY[traitType] or nil
end

local function RecomputeResearchScrollReadyAt(rs, now)
    local activeMax = (type(rs.allReadyAt) == "number" and rs.allReadyAt > now) and rs.allReadyAt or 0
    for _, ts in pairs(rs.byCraft or {}) do
        if type(ts) == "number" and ts > now and ts > activeMax then
            activeMax = ts
        end
    end
    rs.readyAt = activeMax
end

local function SnapshotTraitResearch(charRec, now)
    if charRec.traitResearch and charRec.traitResearch.allMaxed == true then
        return
    end
    if not GetNumSmithingResearchLines or not GetSmithingResearchLineInfo
        or not GetSmithingResearchLineTraitInfo or not GetSmithingResearchLineTraitTimes
    then
        return
    end

    local crafts = {}
    local totalMissing = 0
    local nonNirnhonedMissing = 0
    local unstartedTotal = 0
    local unstartedNonNirnhoned = 0

    for _, spec in ipairs(RESEARCH_CRAFTS) do
        local cType = spec.craftType
        local maxSlots = (GetMaxSimultaneousSmithingResearch and GetMaxSimultaneousSmithingResearch(cType)) or 1
        if maxSlots < 1 then maxSlots = 1 end

        local activeEntries = {}
        local missingByTrait = {}
        local unstartedByTrait = {}
        local craftMissing = 0
        local craftNonNirnMissing = 0
        local craftUnstarted = 0
        local craftUnstartedNonNirn = 0

        local numLines = GetNumSmithingResearchLines(cType)
        for lineIdx = 1, numLines do
            local _, _, numTraits = GetSmithingResearchLineInfo(cType, lineIdx)
            for traitIdx = 1, (numTraits or 0) do
                local traitType, _, known = GetSmithingResearchLineTraitInfo(cType, lineIdx, traitIdx)
                if not known then
                    local optKey = GetOptionalTraitKey(traitType)
                    local isNirn = (optKey == "nirnhoned")
                    craftMissing = craftMissing + 1
                    if not isNirn then
                        craftNonNirnMissing = craftNonNirnMissing + 1
                    end
                    if optKey then
                        missingByTrait[optKey] = (missingByTrait[optKey] or 0) + 1
                    end
                    local _, remainingSecs = GetSmithingResearchLineTraitTimes(cType, lineIdx, traitIdx)
                    if remainingSecs and remainingSecs > 0 then
                        table.insert(activeEntries, { finTs = now + remainingSecs, traitKey = optKey or "" })
                    else
                        craftUnstarted = craftUnstarted + 1
                        if not isNirn then
                            craftUnstartedNonNirn = craftUnstartedNonNirn + 1
                        end
                        if optKey then
                            unstartedByTrait[optKey] = (unstartedByTrait[optKey] or 0) + 1
                        end
                    end
                end
            end
        end

        table.sort(activeEntries, function(a, b) return a.finTs < b.finTs end)
        local activeFinishes = {}
        local activeFinishTraits = {}
        for idx = 1, #activeEntries do
            activeFinishes[idx] = activeEntries[idx].finTs
            activeFinishTraits[idx] = activeEntries[idx].traitKey
        end

        crafts[spec.key] = {
            maxSlots = maxSlots,
            activeFinishes = activeFinishes,
            activeFinishTraits = activeFinishTraits,
            totalMissing = craftMissing,
            nonNirnhonedMissing = craftNonNirnMissing,
            unstarted = craftUnstarted,
            unstartedNonNirnhoned = craftUnstartedNonNirn,
            missingByTrait = missingByTrait,
            unstartedByTrait = unstartedByTrait,
        }

        totalMissing = totalMissing + craftMissing
        nonNirnhonedMissing = nonNirnhonedMissing + craftNonNirnMissing
        unstartedTotal = unstartedTotal + craftUnstarted
        unstartedNonNirnhoned = unstartedNonNirnhoned + craftUnstartedNonNirn
    end

    local allMaxed = (totalMissing == 0)
    local onlyNirnhoned = (not allMaxed) and (
        (unstartedTotal > 0 and unstartedNonNirnhoned == 0)
        or (unstartedTotal == 0 and nonNirnhonedMissing == 0)
    )

    charRec.traitResearch = {
        allMaxed = allMaxed,
        onlyNirnhoned = onlyNirnhoned,
        totalMissing = totalMissing,
        nonNirnhonedMissing = nonNirnhonedMissing,
        unstartedTotal = unstartedTotal,
        unstartedNonNirnhoned = unstartedNonNirnhoned,
        crafts = crafts,
    }
end
I.SnapshotTraitResearch = SnapshotTraitResearch

-- Verified Rolis Hlaalu 1-day Research Scroll item IDs (20h cooldown; locale-independent).
local RESEARCH_SCROLL_ITEM_ID_TO_CRAFT = {
    [125473] = "blacksmithing", -- Research Scroll, Blacksmithing, 1 Day
    [125474] = "clothing",      -- Research Scroll, Clothing, 1 Day
    [125475] = "woodworking",   -- Research Scroll, Woodworking, 1 Day
    [138814] = "jewelry",       -- Research Scroll, Jewelry Crafting, 1 Day
}

-- Verified Crown Store / Daily Login Instant Research Scrolls (no 20h cooldown; explicitly excluded).
local NO_COOLDOWN_RESEARCH_SCROLL_ITEM_IDS = {
    [125450] = true, -- Instant Blacksmithing Research
    [125464] = true, -- Instant Clothing Research
    [125467] = true, -- Instant Woodworking Research
    [125470] = true, -- Instant All Research
    [125472] = true, -- Instant All Research, Major
    [135124] = true, -- Bound Instant All Research
    [139056] = true, -- Instant Jewelry Crafting Research
}

local localizedResearchCraftList = nil

local function GetLocalizedResearchCraftList()
    if localizedResearchCraftList ~= nil then
        return localizedResearchCraftList
    end
    localizedResearchCraftList = {}
    if type(GetCraftingSkillName) == "function" then
        for _, spec in ipairs(RESEARCH_CRAFTS) do
            if spec.craftType then
                local raw = GetCraftingSkillName(spec.craftType)
                if type(raw) == "string" and raw ~= "" then
                    local formatted = zo_strformat and zo_strformat("<<1>>", raw) or raw
                    local lower = SafeLower(formatted)
                    if lower ~= "" then
                        table.insert(localizedResearchCraftList, { name = lower, key = spec.key })
                    end
                end
            end
        end
        table.sort(localizedResearchCraftList, function(a, b)
            return #a.name > #b.name
        end)
    end
    return localizedResearchCraftList
end

local function MatchResearchCraftFromName(nameLower)
    if not nameLower or nameLower == "" then return nil end
    local locList = GetLocalizedResearchCraftList()
    for i = 1, #locList do
        if nameLower:find(locList[i].name, 1, true) then
            return locList[i].key
        end
    end
    if nameLower:find("blacksmith", 1, true) then return "blacksmithing" end
    if nameLower:find("cloth", 1, true) then return "clothing" end
    if nameLower:find("woodwork", 1, true) then return "woodworking" end
    if nameLower:find("jewelry", 1, true) then return "jewelry" end
    return nil
end

local function ClassifyResearchScrollName(nameLower)
    if not nameLower or nameLower == "" then return nil end
    if not nameLower:find("research", 1, true) or not nameLower:find("scroll", 1, true) then
        return nil
    end
    -- Crown Store instant research scrolls have no cooldown
    if nameLower:find("crown", 1, true) then
        return nil
    end
    return MatchResearchCraftFromName(nameLower) or "all"
end

local function ClassifyResearchScrollSlot(bagId, slot)
    -- 1. Locale-independent O(1) itemId lookup first (immediately skip empty slots)
    if type(GetItemId) == "function" then
        local itemId = GetItemId(bagId, slot)
        if not itemId or itemId == 0 then
            return nil
        end
        local byId = RESEARCH_SCROLL_ITEM_ID_TO_CRAFT[itemId]
        if byId then
            return byId
        end
        if NO_COOLDOWN_RESEARCH_SCROLL_ITEM_IDS[itemId] then
            return nil
        end
    end

    -- 2. Exclude Crown Store / Crown Crate scrolls (no 20h cooldown)
    if IsItemFromCrownStore and IsItemFromCrownStore(bagId, slot) then
        return nil
    end
    if IsItemFromCrownCrate and IsItemFromCrownCrate(bagId, slot) then
        return nil
    end

    -- 3. Specialized item type & localized craft-name classification
    if type(GetItemType) == "function" then
        local itemType, specType = GetItemType(bagId, slot)
        if ITEMTYPE_CROWN_ITEM and itemType == ITEMTYPE_CROWN_ITEM then
            return nil
        end
        if SPECIALIZED_ITEMTYPE_TROPHY_SCROLL and specType == SPECIALIZED_ITEMTYPE_TROPHY_SCROLL then
            local rawName = GetItemName(bagId, slot)
            if rawName and rawName ~= "" then
                local nameLower = SafeLower(rawName)
                -- Unbound trophy scroll mentioning a localized research craft name (excludes XP scrolls & bound Crown/login instant scrolls)
                if not (IsItemBound and IsItemBound(bagId, slot)) then
                    local locCraft = MatchResearchCraftFromName(nameLower)
                    if locCraft then
                        return locCraft
                    end
                end
                return ClassifyResearchScrollName(nameLower)
            end
            return nil
        end
        -- Fast-skip non-trophy items (all known 1-day scrolls were already handled by itemId above)
        if ITEMTYPE_TROPHY and itemType ~= ITEMTYPE_TROPHY then
            return nil
        end
    end

    -- 4. Fallback for environments without GetItemType
    local rawName = GetItemName(bagId, slot)
    if rawName and rawName ~= "" then
        return ClassifyResearchScrollName(SafeLower(rawName))
    end
    return nil
end

local RESEARCH_SCROLL_BAGS = {}
if BAG_BACKPACK ~= nil then table.insert(RESEARCH_SCROLL_BAGS, BAG_BACKPACK) end
if BAG_BANK ~= nil then table.insert(RESEARCH_SCROLL_BAGS, BAG_BANK) end
if BAG_SUBSCRIBER_BANK ~= nil then table.insert(RESEARCH_SCROLL_BAGS, BAG_SUBSCRIBER_BANK) end

local function SnapshotResearchScroll(charRec, now)
    charRec.researchScroll = charRec.researchScroll or { readyAt = 0, allReadyAt = 0, byCraft = {} }
    local rs = charRec.researchScroll
    rs.byCraft = rs.byCraft or {}
    if type(rs.allReadyAt) ~= "number" then rs.allReadyAt = 0 end

    -- Clear already-expired craft and "all" scroll cooldowns
    for k, ts in pairs(rs.byCraft) do
        if type(ts) ~= "number" or ts <= now then
            rs.byCraft[k] = nil
        end
    end
    if rs.allReadyAt <= now then
        rs.allReadyAt = 0
    end

    local skipBagScan = charRec.traitResearch and charRec.traitResearch.allMaxed == true
    if not skipBagScan and GetBagSize and GetItemName and GetItemCooldownInfo then
        local observedReadyByCraft = {}
        local observedCooldownByCraft = {}

        for _, bagId in ipairs(RESEARCH_SCROLL_BAGS) do
            local size = GetBagSize(bagId)
            for slot = 0, size - 1 do
                local cKey = ClassifyResearchScrollSlot(bagId, slot)
                if cKey then
                    local remainMs = GetItemCooldownInfo(bagId, slot)
                    if remainMs > 1000 then
                        local readyAt = now + (remainMs / 1000)
                        if not observedCooldownByCraft[cKey] or readyAt > observedCooldownByCraft[cKey] then
                            observedCooldownByCraft[cKey] = readyAt
                        end
                    else
                        observedReadyByCraft[cKey] = true
                    end
                end
            end
        end

        for cKey, readyAt in pairs(observedCooldownByCraft) do
            if cKey == "all" then
                rs.allReadyAt = readyAt
            else
                rs.byCraft[cKey] = readyAt
            end
        end
        for cKey in pairs(observedReadyByCraft) do
            if not observedCooldownByCraft[cKey] then
                if cKey == "all" then
                    rs.allReadyAt = 0
                else
                    rs.byCraft[cKey] = nil
                end
            end
        end
    end

    -- Recompute overall max cooldown strictly from rs.allReadyAt and rs.byCraft (never seeded from stale rs.readyAt)
    RecomputeResearchScrollReadyAt(rs, now)
end
I.SnapshotResearchScroll = SnapshotResearchScroll

--------------------------------------------------------------------------------
-- Primary Home Info & Zone-Scoped Grand Master Set Stations Scanner
--------------------------------------------------------------------------------

local function SnapshotPrimaryHomeInfo(acctRec)
    if not acctRec or not GetHousingPrimaryHouse then return end
    local primaryId = GetHousingPrimaryHouse()
    acctRec.setStations = acctRec.setStations or { primaryHouseId = 0, primaryHouseName = "", stations = {} }
    if primaryId > 0 then
        acctRec.setStations.primaryHouseId = primaryId
        if GetCollectibleIdForHouse and GetCollectibleName then
            local cid = GetCollectibleIdForHouse(primaryId)
            if cid and cid > 0 then
                local hName = zo_strformat("<<1>>", GetCollectibleName(cid))
                if hName ~= "" then
                    acctRec.setStations.primaryHouseName = hName
                end
            end
        end
    end
end
I.SnapshotPrimaryHomeInfo = SnapshotPrimaryHomeInfo

-- Zone-scoped Grand Master Crafting Station scanner (runs ONLY inside the account's own Primary Home!)
local function ScanActiveConsolidatedStation()
    if not DT.DataStore or not DT.DataStore.root then return end
    if not IsOwnerOfCurrentHouse or not IsOwnerOfCurrentHouse() then return end
    if not GetCurrentZoneHouseId or not GetHousingPrimaryHouse then return end

    local houseId = GetCurrentZoneHouseId()
    local primaryId = GetHousingPrimaryHouse()
    if houseId <= 0 or houseId ~= primaryId then return end

    if not GetCraftingInteractionMode or GetCraftingInteractionMode() ~= CRAFTING_INTERACTION_MODE_CONSOLIDATED_STATION then
        return
    end
    if not GetCraftingInteractionType or not GetNumConsolidatedSmithingSets
        or not GetConsolidatedSmithingItemSetIdByIndex or not IsConsolidatedSmithingItemSetIdUnlocked
    then
        return
    end

    local craftType = GetCraftingInteractionType()
    local stKey = CRAFT_TYPE_TO_STATION_KEY[craftType]
    if not stKey then return end

    local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
    if not acctRec then return end
    SnapshotPrimaryHomeInfo(acctRec)

    local catalog = DT.DataStore.root.craftableSets
    local total = GetNumConsolidatedSmithingSets()
    local unlockedCount = 0
    local setsMap = {}

    for idx = 1, total do
        local setId = GetConsolidatedSmithingItemSetIdByIndex(idx)
        if setId and setId > 0 then
            if not catalog[setId] then
                local setName = (GetItemSetName and GetItemSetName(setId))
                    or (GetItemSetInfo and select(2, GetItemSetInfo(setId)))
                    or ("Set #" .. tostring(setId))
                setName = zo_strformat("<<1>>", setName)
                catalog[setId] = { id = setId, name = setName }
            end

            local unlocked = IsConsolidatedSmithingItemSetIdUnlocked(setId) == true
            if unlocked then
                setsMap[setId] = true
                unlockedCount = unlockedCount + 1
            end
        end
    end

    acctRec.setStations.stations[stKey] = {
        sets = setsMap,
        unlockedCount = unlockedCount,
        totalCount = total,
        lastScanned = GetTimeStamp(),
    }

    NotifyUI()
end

function Trackers.UpdatePrimaryHomeStationListener()
    local houseId = GetCurrentZoneHouseId()
    local primaryId = GetHousingPrimaryHouse()
    local isOwner = (IsOwnerOfCurrentHouse and IsOwnerOfCurrentHouse()) == true
    local inPrimaryHome = isOwner and (houseId > 0) and (houseId == primaryId)

    local ns = DT.name .. "_PrimaryHomeStations"
    if inPrimaryHome and not primaryHomeStationsRegistered then
        primaryHomeStationsRegistered = true
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_CRAFTING_STATION_INTERACT, ScanActiveConsolidatedStation)
        if EVENT_CONSOLIDATED_STATION_SETS_UPDATED then
            EVENT_MANAGER:RegisterForEvent(ns, EVENT_CONSOLIDATED_STATION_SETS_UPDATED, ScanActiveConsolidatedStation)
        end
    elseif not inPrimaryHome and primaryHomeStationsRegistered then
        primaryHomeStationsRegistered = false
        EVENT_MANAGER:UnregisterForEvent(ns, EVENT_CRAFTING_STATION_INTERACT)
        if EVENT_CONSOLIDATED_STATION_SETS_UPDATED then
            EVENT_MANAGER:UnregisterForEvent(ns, EVENT_CONSOLIDATED_STATION_SETS_UPDATED)
        end
    end
end

local function OnPrimaryResidenceChanged()
    if DT.DataStore and DT.DataStore.root then
        local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
        if acctRec then
            SnapshotPrimaryHomeInfo(acctRec)
        end
    end
    Trackers.UpdatePrimaryHomeStationListener()
    NotifyUI()
end

local primaryHomeChangeRegistered = false
function I.RegisterPrimaryHomeEvents()
    if primaryHomeChangeRegistered then return end
    primaryHomeChangeRegistered = true
    if EVENT_HOUSING_PRIMARY_RESIDENCE_SET then
        EVENT_MANAGER:RegisterForEvent(DT.name .. "_PrimaryHome", EVENT_HOUSING_PRIMARY_RESIDENCE_SET, OnPrimaryResidenceChanged)
    end
    if COLLECTIONS_BOOK_SINGLETON and COLLECTIONS_BOOK_SINGLETON.RegisterCallback then
        COLLECTIONS_BOOK_SINGLETON:RegisterCallback("PrimaryResidenceSet", OnPrimaryResidenceChanged)
    end
    if SecurePostHook and SetHousingPrimaryHouse then
        SecurePostHook("SetHousingPrimaryHouse", function()
            if zo_callLater then
                zo_callLater(OnPrimaryResidenceChanged, 0)
            else
                OnPrimaryResidenceChanged()
            end
        end)
    end
end
