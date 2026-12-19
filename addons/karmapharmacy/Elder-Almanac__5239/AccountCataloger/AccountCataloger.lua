local AccountCataloger = {
    name = "AccountCataloger",
    version = 1,
}

local AC = AccountCataloger
local hasScannedThisSession = false
local initialScanComplete = false
local activeBankingBag = nil
local pendingSyncFlags = { char = false, bank = false, houseBag = nil }
local SYNC_TIMER_NAME = "AccountCataloger_LiveSync"
local GB_TIMER_NAME = "AccountCataloger_GuildBankSync"
local TH_TIMER_NAME = "AccountCataloger_TradingHouseSync"
local PLACED_TIMER_NAME = "AccountCataloger_PlacedFurnishingsSync"

local defaults = {
    characters = {},
    bank = {},
    craftBag = {},
    houseChests = {},
    guildBanks = {},
    guildRosterInfo = {},
    tradingListings = {},
    collectibles = {},
    antiquityLeads = {},
    antiquityCodex = {},
    setCollections = {},
    seasonTomes = {},
    tribute = {},
    accountCurrencies = {},
    achievements = {},
    titles = {},
    furnishings = {},
    placedFurnishings = {},
    houseLimits = {},
    scribing = {},
    activities = {},
    mailbox = {},
    lastUpdated = 0,
}

local HOUSE_CHEST_BAGS = {
    [BAG_HOUSE_BANK_ONE]   = "Storage Chest 1",
    [BAG_HOUSE_BANK_TWO]   = "Storage Chest 2",
    [BAG_HOUSE_BANK_THREE] = "Storage Chest 3",
    [BAG_HOUSE_BANK_FOUR]  = "Storage Chest 4",
    [BAG_HOUSE_BANK_FIVE]  = "Storage Chest 5",
    [BAG_HOUSE_BANK_SIX]   = "Storage Chest 6",
    [BAG_HOUSE_BANK_SEVEN] = "Storage Chest 7",
    [BAG_HOUSE_BANK_EIGHT] = "Storage Chest 8",
    [BAG_HOUSE_BANK_NINE]  = "Storage Chest 9",
    [BAG_HOUSE_BANK_TEN]   = "Storage Chest 10",
}

local RESEARCH_CRAFT_TYPES = {
    [CRAFTING_TYPE_BLACKSMITHING] = "Blacksmithing",
    [CRAFTING_TYPE_CLOTHIER]      = "Clothing",
    [CRAFTING_TYPE_WOODWORKING]   = "Woodworking",
    [CRAFTING_TYPE_JEWELRYCRAFTING] = "Jewelry",
}

--------------------------------------------------------------------------------
-- 1. Bag & Inventory Scanner (with Category & Item Type Tracking)
--------------------------------------------------------------------------------
local function ScanBag(bagId)
    local items = {}

    if bagId == BAG_VIRTUAL then
        local slotId = GetNextVirtualBagSlotId(nil)
        while slotId do
            local itemLink = GetItemLink(bagId, slotId)
            if itemLink and itemLink ~= "" then
                local itemType, specType = GetItemLinkItemType(itemLink)
                local catName = zo_strformat("<<1>>", GetString("SI_ITEMTYPE", itemType))
                if catName == "" then catName = "Crafting Material" end
                table.insert(items, {
                    name = zo_strformat("<<1>>", GetItemName(bagId, slotId)),
                    link = itemLink,
                    count = GetSlotStackSize(bagId, slotId),
                    quality = GetItemDisplayQuality(bagId, slotId),
                    id = GetItemId(bagId, slotId),
                    itemType = itemType,
                    specializedItemType = specType,
                    category = catName,
                })
            end
            slotId = GetNextVirtualBagSlotId(slotId)
        end
        return items
    end

    if bagId == BAG_GUILDBANK then
        local getNextSlot = GetNextGuildBankSlotId
        if not getNextSlot and ZO_GetNextBagSlotIndex then
            getNextSlot = function(prev) return ZO_GetNextBagSlotIndex(BAG_GUILDBANK, prev) end
        end

        if getNextSlot then
            local slotId = getNextSlot(nil)
            while slotId ~= nil do
                local itemLink = GetItemLink(bagId, slotId)
                if not itemLink or itemLink == "" then
                    if GetGuildBankItemLink then
                        itemLink = GetGuildBankItemLink(slotId)
                    end
                end
                if itemLink and itemLink ~= "" then
                    local itemType, specType = GetItemLinkItemType(itemLink)
                    local equipType = GetItemLinkEquipType(itemLink)
                    local catName = zo_strformat("<<1>>", GetString("SI_ITEMTYPE", itemType))
                    if catName == "" then catName = "Other" end
                    local count = GetSlotStackSize(bagId, slotId)
                    if not count or count == 0 then
                        if GetGuildBankItemInfo then
                            local _, stackCount = GetGuildBankItemInfo(slotId)
                            count = stackCount or 1
                        else
                            count = 1
                        end
                    end
                    table.insert(items, {
                        name = zo_strformat("<<1>>", GetItemName(bagId, slotId)),
                        link = itemLink,
                        count = count,
                        quality = GetItemDisplayQuality(bagId, slotId),
                        id = GetItemId(bagId, slotId),
                        itemType = itemType,
                        specializedItemType = specType,
                        equipType = equipType,
                        category = catName,
                    })
                end
                slotId = getNextSlot(slotId)
            end
            return items
        end
    end

    local bagSize = GetBagSize(bagId)
    for slotIndex = 0, bagSize - 1 do
        local itemLink = GetItemLink(bagId, slotIndex)
        if itemLink and itemLink ~= "" then
            local itemType, specType = GetItemLinkItemType(itemLink)
            local equipType = GetItemLinkEquipType(itemLink)
            local catName = zo_strformat("<<1>>", GetString("SI_ITEMTYPE", itemType))
            if catName == "" then catName = "Other" end
            table.insert(items, {
                name = zo_strformat("<<1>>", GetItemName(bagId, slotIndex)),
                link = itemLink,
                count = GetSlotStackSize(bagId, slotIndex),
                quality = GetItemDisplayQuality(bagId, slotIndex),
                id = GetItemId(bagId, slotIndex),
                itemType = itemType,
                specializedItemType = specType,
                equipType = equipType,
                category = catName,
            })
        end
    end
    return items
end

--------------------------------------------------------------------------------
-- 2. Build, Equipped Sets & Action Bars Scanner
--------------------------------------------------------------------------------
local function ScanBuildAndSets()
    local sets = {}
    local bars = { front = {}, back = {} }

    local bagSize = GetBagSize(BAG_WORN)
    for slotIndex = 0, bagSize - 1 do
        local itemLink = GetItemLink(BAG_WORN, slotIndex)
        if itemLink and itemLink ~= "" then
            local hasSet, setName, _, _, maxEquipped, setId = GetItemLinkSetInfo(itemLink, true)
            if hasSet then
                local formattedName = zo_strformat("<<1>>", setName)
                if not sets[setId] then
                    sets[setId] = { name = formattedName, count = 0, max = maxEquipped }
                end
                local equipType = GetItemLinkEquipType(itemLink)
                local weight = (equipType == EQUIP_TYPE_TWO_HAND) and 2 or 1
                sets[setId].count = sets[setId].count + weight
            end
        end
    end

    for slotIndex = 3, 8 do
        local frontId = GetSlotBoundId(slotIndex, HOTBAR_CATEGORY_PRIMARY)
        local backId = GetSlotBoundId(slotIndex, HOTBAR_CATEGORY_BACKUP)
        if frontId and frontId > 0 then
            table.insert(bars.front, zo_strformat("<<1>>", GetAbilityName(frontId)))
        end
        if backId and backId > 0 then
            table.insert(bars.back, zo_strformat("<<1>>", GetAbilityName(backId)))
        end
    end

    return {
        activeSets = sets,
        actionBars = bars,
    }
end

--------------------------------------------------------------------------------
-- 3. Champion Points Scanner (Pools & Slotted Stars)
--------------------------------------------------------------------------------
local function ScanChampionPoints()
    local cpData = {
        totalEarned = GetPlayerChampionPointsEarned(),
        disciplines = {},
        slottedStars = {},
    }

    if GetNumChampionDisciplines then
        for disciplineIndex = 1, GetNumChampionDisciplines() do
            local disciplineId = GetChampionDisciplineId(disciplineIndex)
            local name = zo_strformat("<<1>>", GetChampionDisciplineName(disciplineId))
            cpData.disciplines[name] = {
                spent = GetNumSpentChampionPoints(disciplineId),
                unspent = GetNumUnspentChampionPoints(disciplineId),
            }
        end
    end

    if HOTBAR_CATEGORY_CHAMPION and GetSlotBoundId then
        for slotIndex = 1, 12 do
            local skillId = GetSlotBoundId(slotIndex, HOTBAR_CATEGORY_CHAMPION)
            if skillId and skillId > 0 then
                table.insert(cpData.slottedStars, {
                    slot = slotIndex,
                    id = skillId,
                    name = zo_strformat("<<1>>", GetChampionSkillName(skillId)),
                    points = GetNumPointsSpentOnChampionSkill(skillId),
                })
            end
        end
    end

    return cpData
end

--------------------------------------------------------------------------------
-- 4. Riding Skills & Trait Research Scanners
--------------------------------------------------------------------------------
local function ScanRidingSkills()
    local inventoryBonus, maxInventoryBonus, staminaBonus, maxStaminaBonus, speedBonus, maxSpeedBonus = GetRidingStats()
    local timeUntilNextTrainMs = GetTimeUntilCanBeTrained()

    return {
        speed = speedBonus,
        maxSpeed = maxSpeedBonus,
        stamina = staminaBonus,
        maxStamina = maxStaminaBonus,
        capacity = inventoryBonus,
        maxCapacity = maxInventoryBonus,
        readyToTrain = (timeUntilNextTrainMs == 0),
        nextTrainTimestamp = GetTimeStamp() + math.floor((timeUntilNextTrainMs or 0) / 1000),
    }
end

local function ScanCraftingTraits()
    local traitsData = {}

    for craftType, craftName in pairs(RESEARCH_CRAFT_TYPES) do
        local craftEntry = {
            known = {},
            researching = {},
        }

        local numLines = GetNumSmithingResearchLines(craftType)
        for lineIndex = 1, numLines do
            local lineName, _, numTraits = GetSmithingResearchLineInfo(craftType, lineIndex)
            local formattedLineName = zo_strformat("<<1>>", lineName)
            craftEntry.known[formattedLineName] = {}

            for traitIndex = 1, (numTraits or 0) do
                local traitType, _, known = GetSmithingResearchLineTraitInfo(craftType, lineIndex, traitIndex)
                local traitName = zo_strformat("<<1>>", GetString("SI_ITEMTRAITTYPE", traitType))

                if known then
                    table.insert(craftEntry.known[formattedLineName], traitName)
                else
                    local durationMs, remainingMs = GetSmithingResearchLineTraitTimes(craftType, lineIndex, traitIndex)
                    if durationMs and remainingMs then
                        table.insert(craftEntry.researching, {
                            item = formattedLineName,
                            trait = traitName,
                            completesAt = GetTimeStamp() + math.floor(remainingMs / 1000),
                        })
                    end
                end
            end
        end

        traitsData[craftName] = craftEntry
    end

    return traitsData
end

--------------------------------------------------------------------------------
-- 5. Motifs & Known Recipes / Furnishing Plans Scanners
--------------------------------------------------------------------------------
local function ScanMotifs()
    local motifs = {}

    -- 1. Native Lore Library Scanner (Official per-character crafting motif journal)
    local numLoreCats = GetNumLoreCategories()
    for catIndex = 1, numLoreCats do
        local catName, numCollections = GetLoreCategoryInfo(catIndex)
        local lowerCat = string.lower(catName or "")

        -- Matches "Crafting Motifs" across English, French, German, Spanish, Russian, Japanese
        if string.find(lowerCat, "motif") or string.find(lowerCat, "style") or string.find(lowerCat, "craft") or string.find(lowerCat, "artisanat") or string.find(lowerCat, "handwerk") or string.find(lowerCat, "estilo") then
            for colIndex = 1, (numCollections or 0) do
                local colName, _, knownBooks, totalBooks = GetLoreCollectionInfo(catIndex, colIndex)
                if colName and totalBooks and totalBooks > 0 then
                    local styleName = zo_strformat("<<1>>", colName)
                    local knownChapters = {}
                    local count = 0

                    for bookIndex = 1, totalBooks do
                        local title, _, known = GetLoreBookInfo(catIndex, colIndex, bookIndex)
                        if known then
                            count = count + 1
                            table.insert(knownChapters, zo_strformat("<<1>>", title or ("Chapter " .. tostring(bookIndex))))
                        end
                    end

                    if knownBooks and knownBooks > count then
                        count = knownBooks
                    end

                    if count > 0 then
                        motifs[colIndex] = {
                            name = styleName,
                            knownCount = count,
                            totalChapters = totalBooks,
                            complete = (count >= totalBooks),
                            chapters = (count >= totalBooks) and "ALL" or knownChapters,
                        }
                    end
                end
            end
        end
    end

    -- 2. Fallback: Style Master Achievements (if Eidetic Memory is not unlocked on this character)
    if next(motifs) == nil then
        local numAchCats = GetNumAchievementCategories()
        for achCatIdx = 1, numAchCats do
            local achCatName, numSubCats, numAchs = GetAchievementCategoryInfo(achCatIdx)
            local lowerAchCat = string.lower(achCatName or "")
            if string.find(lowerAchCat, "craft") or string.find(lowerAchCat, "style") or string.find(lowerAchCat, "artisanat") or string.find(lowerAchCat, "handwerk") then
                local function CheckAchievementList(subIdx, count)
                    for aIdx = 1, (count or 0) do
                        local aId = GetAchievementId(achCatIdx, subIdx, aIdx)
                        if aId and aId > 0 then
                            local aName, _, _, _, aCompleted = GetAchievementInfo(aId)
                            local lowerAName = string.lower(aName or "")
                            if string.find(lowerAName, "style master") or string.find(lowerAName, "motif") then
                                local numCriteria = GetAchievementNumCriteria(aId)
                                if numCriteria > 0 then
                                    local styleName = zo_strformat("<<1>>", aName)
                                    styleName = string.gsub(styleName, " Style Master", "")
                                    styleName = string.gsub(styleName, " Master", "")
                                    local knownChapters = {}
                                    local knownCount = 0
                                    for cIdx = 1, numCriteria do
                                        local critDesc, numComp, numReq = GetAchievementCriterion(aId, cIdx)
                                        if numComp and numReq and numComp >= numReq then
                                            knownCount = knownCount + 1
                                            table.insert(knownChapters, zo_strformat("<<1>>", critDesc or ("Chapter " .. tostring(cIdx))))
                                        end
                                    end
                                    if aCompleted then
                                        knownCount = numCriteria
                                    end
                                    if knownCount > 0 then
                                        motifs[aId] = {
                                            name = styleName,
                                            knownCount = knownCount,
                                            totalChapters = numCriteria,
                                            complete = (knownCount >= numCriteria),
                                            chapters = (knownCount >= numCriteria) and "ALL" or knownChapters,
                                        }
                                    end
                                end
                            end
                        end
                    end
                end

                CheckAchievementList(nil, numAchs or 0)
                for sIdx = 1, (numSubCats or 0) do
                    local _, sNumAchs = GetAchievementSubCategoryInfo(achCatIdx, sIdx)
                    CheckAchievementList(sIdx, sNumAchs or 0)
                end
            end
        end
    end

    -- 3. Third Fallback: LibCharacterKnowledge (if loaded by another addon)
    if next(motifs) == nil and LibCharacterKnowledge and LibCharacterKnowledge.GetMotifKnowledgeForCharacter then
        local charId = GetCurrentCharacterId()
        local numStyles = GetNumValidItemStyles()
        for i = 1, numStyles do
            local styleId = GetValidItemStyleId(i)
            local styleName = zo_strformat("<<1>>", GetItemStyleName(styleId))
            local knownChapters = {}
            local count = 0
            for chapter = 1, 14 do
                local status = LibCharacterKnowledge.GetMotifKnowledgeForCharacter(charId, styleId, chapter)
                if status == LibCharacterKnowledge.KNOWLEDGE_KNOWN then
                    count = count + 1
                    local chName = zo_strformat("<<1>>", GetString("SI_ITEMSTYLECHAPTER", chapter))
                    table.insert(knownChapters, chName)
                end
            end
            if count > 0 then
                motifs[styleId] = {
                    name = styleName,
                    knownCount = count,
                    totalChapters = 14,
                    complete = (count >= 14),
                    chapters = (count >= 14) and "ALL" or knownChapters,
                }
            end
        end
    end

    return motifs
end

local function ScanRecipes()
    local knownRecipes = {
        furnishings = {},
        provisioning = {},
    }

    local numLists = GetNumRecipeLists()
    for listIndex = 1, numLists do
        local listName, numRecipes = GetRecipeListInfo(listIndex)
        local formattedCategory = zo_strformat("<<1>>", listName)

        for recipeIndex = 1, (numRecipes or 0) do
            local known, recipeName, _, _, _, _, craftType = GetRecipeInfo(listIndex, recipeIndex)
            if known then
                local resultLink = GetRecipeResultItemLink(listIndex, recipeIndex)
                local entry = {
                    name = zo_strformat("<<1>>", recipeName),
                    category = formattedCategory,
                    resultItemId = GetItemLinkItemId(resultLink),
                }

                if craftType == CRAFTING_TYPE_PROVISIONING then
                    table.insert(knownRecipes.provisioning, entry)
                else
                    entry.station = zo_strformat("<<1>>", GetCraftingSkillName(craftType))
                    table.insert(knownRecipes.furnishings, entry)
                end
            end
        end
    end

    return knownRecipes
end

--------------------------------------------------------------------------------
-- 5b. Extended Character Scanners (Attributes, Skills, Titles, Mundus, Companion)
--------------------------------------------------------------------------------
local function ScanAttributes()
    local hp = (GetAttributeSpendState and GetAttributeSpendState(ATTRIBUTE_HEALTH)) or (GetAttributePoints and GetAttributePoints(ATTRIBUTE_HEALTH)) or 0
    local mag = (GetAttributeSpendState and GetAttributeSpendState(ATTRIBUTE_MAGICKA)) or (GetAttributePoints and GetAttributePoints(ATTRIBUTE_MAGICKA)) or 0
    local stam = (GetAttributeSpendState and GetAttributeSpendState(ATTRIBUTE_STAMINA)) or (GetAttributePoints and GetAttributePoints(ATTRIBUTE_STAMINA)) or 0
    local unspent = (GetAttributeUnspentPoints and GetAttributeUnspentPoints()) or 0
    return {
        health = hp,
        magicka = mag,
        stamina = stam,
        unspent = unspent,
    }
end

local function ScanCraftingSkills()
    local skills = {}
    local numLines = (GetNumSkillLines and GetNumSkillLines(SKILL_TYPE_TRADESKILL)) or 0
    for i = 1, numLines do
        local name, rank = GetSkillLineInfo(SKILL_TYPE_TRADESKILL, i)
        if name and name ~= "" then
            skills[zo_strformat("<<1>>", name)] = rank or 0
        end
    end
    return skills
end

local function ScanMundusStone()
    local numBuffs = (GetNumBuffs and GetNumBuffs("player")) or 0
    local mundusBoon = ""
    for i = 1, numBuffs do
        local buffName = GetUnitBuffInfo("player", i)
        local bName = zo_strformat("<<1>>", buffName or "")
        if bName == "The Lover" or bName == "The Thief" or bName == "The Shadow" or
           bName == "The Warrior" or bName == "The Mage" or bName == "The Tower" or
           bName == "The Steed" or bName == "The Lady" or bName == "The Lord" or
           bName == "The Atronach" or bName == "The Ritual" or bName == "The Serpent" or
           bName == "The Apprentice" then
            mundusBoon = bName
            break
        end
    end
    return mundusBoon
end

local function ScanActiveCompanion()
    local defId = GetActiveCompanionDefId()
    if defId > 0 then
        local name = zo_strformat("<<1>>", GetCompanionName(defId))
        if name == "" then name = "Companion" end
        local level = GetCompanionLevel(defId)
        local rapport = GetActiveCompanionRapport()
        return {
            id = defId,
            name = name,
            level = level,
            rapport = rapport,
        }
    end
    return nil
end

local function ScanLorebooks()
    local collections = {}
    local totalKnown = 0
    local totalBooksAll = 0

    local numCats = GetNumLoreCategories()
    for catIndex = 1, numCats do
        local catName, numCollections = GetLoreCategoryInfo(catIndex)
        local cleanCat = zo_strformat("<<1>>", catName or "")
        local lowerCat = string.lower(cleanCat)
        local isMotifCategory = (string.find(lowerCat, "motif") or string.find(lowerCat, "artisanat") or string.find(lowerCat, "handwerk") or string.find(lowerCat, "estilo"))
            and not (string.find(lowerCat, "shalidor") or string.find(lowerCat, "eidetic"))

        if not isMotifCategory then
            for colIndex = 1, (numCollections or 0) do
                local colName, _, knownBooks, totalBooks = GetLoreCollectionInfo(catIndex, colIndex)
                local cleanCol = zo_strformat("<<1>>", colName or "")
                local known = tonumber(knownBooks) or 0
                local total = tonumber(totalBooks) or 0
                if cleanCol ~= "" and total > 0 then
                    totalKnown = totalKnown + known
                    totalBooksAll = totalBooksAll + total
                    table.insert(collections, {
                        category = cleanCat,
                        name = cleanCol,
                        known = known,
                        total = total,
                    })
                end
            end
        end
    end

    return {
        knownTotal = totalKnown,
        booksTotal = totalBooksAll,
        collections = collections,
    }
end

local function ScanAllSkillLines()
    local lines = {}
    for sType = SKILL_TYPE_ITERATION_BEGIN, SKILL_TYPE_ITERATION_END do
        local typeName = GetString("SI_SKILLTYPE", sType)
        local numLines = GetNumSkillLines(sType)
        for idx = 1, numLines do
            local name, rank, _, skillLineId, advised, _, active, discovered = GetSkillLineInfo(sType, idx)
            local cleanName = zo_strformat("<<1>>", name or "")
            local r = tonumber(rank) or 0
            if cleanName ~= "" and (discovered == true or r > 0 or active == true) then
                table.insert(lines, {
                    typeId = sType,
                    typeName = zo_strformat("<<1>>", typeName),
                    skillLineId = tonumber(skillLineId) or 0,
                    name = cleanName,
                    rank = r,
                    active = active == true,
                    discovered = discovered == true,
                    advised = advised == true,
                })
            end
        end
    end
    return lines
end

local function ScanArmoryBuilds()
    local builds = {}
    local numBuilds = GetNumUnlockedArmoryBuilds()
    for bIdx = 1, numBuilds do
        local bName = zo_strformat("<<1>>", GetArmoryBuildName(bIdx))
        local skillPts = GetArmoryBuildSkillsTotalSpentPoints(bIdx)
        local primaryMundusId = GetArmoryBuildPrimaryMundusStone(bIdx)
        local secondaryMundusId = GetArmoryBuildSecondaryMundusStone(bIdx)
        local curseType = GetArmoryBuildCurseType(bIdx)

        local setsMap = {}
        local equipCount = 0
        for eqSlot = EQUIP_SLOT_ITERATION_BEGIN, EQUIP_SLOT_ITERATION_END do
            local _, bagId, slotIndex = GetArmoryBuildEquipSlotInfo(bIdx, eqSlot)
            if bagId and slotIndex then
                local link = GetItemLink(bagId, slotIndex)
                if link ~= "" then
                    equipCount = equipCount + 1
                    local hasSet, setName, _, _, maxEquipped = GetItemLinkSetInfo(link, false)
                    if hasSet and setName and setName ~= "" then
                        local cleanSet = zo_strformat("<<1>>", setName)
                        local entry = setsMap[cleanSet]
                        if entry then
                            entry.count = entry.count + 1
                        else
                            setsMap[cleanSet] = { name = cleanSet, count = 1, max = maxEquipped or 5 }
                        end
                    end
                end
            end
        end

        local setsList = {}
        for _, sv in pairs(setsMap) do
            table.insert(setsList, sv)
        end

        local mundusText = ""
        if primaryMundusId > 0 then
            mundusText = zo_strformat("<<1>>", GetString("SI_MUNDUSSTONE", primaryMundusId))
        end
        if secondaryMundusId > 0 then
            local m2 = zo_strformat("<<1>>", GetString("SI_MUNDUSSTONE", secondaryMundusId))
            if m2 ~= "" then
                mundusText = (mundusText ~= "") and (mundusText .. " + " .. m2) or m2
            end
        end

        table.insert(builds, {
            index = bIdx,
            name = (bName ~= "") and bName or ("Build " .. tostring(bIdx)),
            skillPointsSpent = skillPts,
            mundus = mundusText,
            curseType = tonumber(curseType) or 0,
            equippedCount = equipCount,
            sets = setsList,
        })
    end
    return builds
end

local function ScanPvpAndEnlightenment()
    local assignedId = GetAssignedCampaignId()
    local guestId = GetGuestCampaignId()
    local cName = (assignedId > 0) and zo_strformat("<<1>>", GetCampaignName(assignedId)) or ""
    local tier, nextProg, nextTot = 0, 0, 0
    if assignedId > 0 then
        tier, nextProg, nextTot = GetPlayerCampaignRewardTierInfo(assignedId)
    end
    local secsLeft = 0
    if assignedId > 0 then
        secsLeft = GetSecondsUntilCampaignEnd(assignedId)
    end
    local pvp = {
        assignedCampaignId = assignedId,
        assignedCampaignName = cName,
        guestCampaignId = guestId,
        rewardTier = tonumber(tier) or 0,
        nextTierProgress = tonumber(nextProg) or 0,
        nextTierTotal = tonumber(nextTot) or 0,
        secondsUntilEnd = tonumber(secsLeft) or 0,
    }
    local enlightened = GetEnlightenedPool()
    return pvp, enlightened
end

local function ScanZoneCompletion()
    local zones = {}
    local seenZoneIds = {}

    local function readPair(zoneId, compType)
        local done = GetNumCompletedZoneActivitiesForZoneCompletionType(zoneId, compType)
        local total = GetNumZoneActivitiesForZoneCompletionType(zoneId, compType)
        return tonumber(done) or 0, tonumber(total) or 0
    end

    local function tryAddZone(zoneId)
        if not zoneId or zoneId <= 0 or seenZoneIds[zoneId] then
            return
        end
        seenZoneIds[zoneId] = true

        local zName = zo_strformat("<<1>>", GetZoneNameById(zoneId))
        local sD, sT = readPair(zoneId, ZONE_COMPLETION_TYPE_PRIORITY_QUESTS)
        local wD, wT = readPair(zoneId, ZONE_COMPLETION_TYPE_WAYSHRINES)
        local dD, dT = readPair(zoneId, ZONE_COMPLETION_TYPE_DELVES)
        local pD, pT = readPair(zoneId, ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS)
        local eD, eT = readPair(zoneId, ZONE_COMPLETION_TYPE_WORLD_EVENTS)
        local bD, bT = readPair(zoneId, ZONE_COMPLETION_TYPE_GROUP_BOSSES)
        local kD, kT = readPair(zoneId, ZONE_COMPLETION_TYPE_SKYSHARDS)
        local mD, mT = readPair(zoneId, ZONE_COMPLETION_TYPE_MAGES_GUILD_BOOKS)

        local anyTotal = sT + wT + dT + pT + eT + bT + kT + mT
        if zName ~= "" and anyTotal > 0 then
            table.insert(zones, {
                zoneId = zoneId,
                name = zName,
                storyDone = sD, storyTotal = sT,
                wayshrinesDone = wD, wayshrinesTotal = wT,
                delvesDone = dD, delvesTotal = dT,
                pubDone = pD, pubTotal = pT,
                eventsDone = eD, eventsTotal = eT,
                bossesDone = bD, bossesTotal = bT,
                skyshardsDone = kD, skyshardsTotal = kT,
                booksDone = mD, booksTotal = mT,
            })
        end
    end

    for k, zoneData in ZONE_STORIES_MANAGER:ZoneListIterator() do
        if type(zoneData) == "table" then
            tryAddZone(zoneData.id or zoneData.zoneId)
        elseif type(k) == "number" then
            tryAddZone(k)
        end
    end

    local numZones = GetNumZones()
    for zoneIndex = 0, numZones do
        tryAddZone(GetZoneId(zoneIndex))
    end

    return zones
end

local function ScanCadwellAlmanac()
    local level = GetCadwellProgressionLevel()
    local zones = {}
    for progLvl = CADWELL_PROGRESSION_LEVEL_SILVER, CADWELL_PROGRESSION_LEVEL_GOLD do
        local tierName = (progLvl == CADWELL_PROGRESSION_LEVEL_GOLD) and "Gold" or "Silver"
        local numZones = GetNumZonesForCadwellProgressionLevel(progLvl)
        for zi = 1, numZones do
            local zName = zo_strformat("<<1>>", GetCadwellZoneInfo(progLvl, zi))
            local done, total = 0, 0
            for pi = 1, 30 do
                local poiName, _, _, _, _, completed = GetCadwellZonePOIInfo(progLvl, zi, pi)
                if not poiName or poiName == "" then break end
                total = total + 1
                if completed then
                    done = done + 1
                end
            end
            if zName ~= "" and total > 0 then
                table.insert(zones, {
                    tier = tierName,
                    name = zName,
                    done = done,
                    total = total,
                })
            end
        end
    end
    return {
        level = level,
        zones = zones,
    }
end

local function UpdateCompanionRecordMap(existingCompanions)
    local map = {}
    if type(existingCompanions) == "table" then
        for k, v in pairs(existingCompanions) do
            map[k] = v
        end
    end
    local defId = GetActiveCompanionDefId()
    if defId > 0 then
        local name = zo_strformat("<<1>>", GetCompanionName(defId))
        if name == "" then name = "Companion" end
        local colId = GetCompanionCollectibleId(defId)
        local level, curXp = GetActiveCompanionLevelInfo()
        local rapport = GetActiveCompanionRapport()
        map[tostring(defId)] = {
            id = defId,
            collectibleId = colId,
            name = name,
            level = tonumber(level) or 1,
            currentXp = tonumber(curXp) or 0,
            rapport = tonumber(rapport) or 0,
            lastSeen = GetTimeStamp(),
        }
    end
    return map
end

--------------------------------------------------------------------------------
-- 6. In-Depth Character Cataloger
--------------------------------------------------------------------------------
function AC:CatalogCharacter()
    local charId = GetCurrentCharacterId()
    local charName = zo_strformat("<<1>>", GetUnitName("player"))
    local existingChar = self.savedVars and self.savedVars.characters and self.savedVars.characters[charId]

    local skyshards = 0
    if GetNumSkyShards then
        skyshards = GetNumSkyShards()
    elseif GetNumSkyshards then
        skyshards = GetNumSkyshards()
    end

    local curTitleIdx = (GetCurrentTitleIndex and GetCurrentTitleIndex()) or 0
    local equippedTitle = (curTitleIdx > 0 and GetTitle and zo_strformat("<<1>>", GetTitle(curTitleIdx))) or ""
    local avaRank = GetUnitAvARank("player")
    local avaName = (GetAvARankName and zo_strformat("<<1>>", GetAvARankName(GetUnitGender("player"), avaRank))) or ""

    local bagSize = GetBagSize(BAG_BACKPACK)
    local bagFree = GetNumBagFreeSlots(BAG_BACKPACK)

    local companionData = ScanActiveCompanion()
    local secsPlayed = GetSecondsPlayed()
    local rapportVal = (companionData and companionData.rapport) or GetActiveCompanionRapport()

    local pvpData, enlightenedPool = ScanPvpAndEnlightenment()
    local companionsMap = UpdateCompanionRecordMap(existingChar and existingChar.companions)

    self.savedVars.characters[charId] = {
        name = charName,
        level = GetUnitLevel("player"),
        championPoints = GetPlayerChampionPointsEarned(),
        class = zo_strformat("<<1>>", GetUnitClass("player")),
        race = zo_strformat("<<1>>", GetUnitRace("player")),
        alliance = GetUnitAlliance("player"),
        avaRank = avaRank,
        avaRankName = avaName,
        currentTitle = equippedTitle,
        secondsPlayed = secsPlayed,
        companionRapport = rapportVal,
        bagCapacity = {
            total = bagSize,
            free = bagFree,
            used = bagSize - bagFree,
        },
        attributes = ScanAttributes(),
        craftingSkills = ScanCraftingSkills(),
        mundus = ScanMundusStone(),
        isVampire = (IsPlayerVampire and IsPlayerVampire()) or false,
        isWerewolf = (IsPlayerWerewolf and IsPlayerWerewolf()) or false,
        companion = companionData,
        unspentSkillPoints = GetAvailableSkillPoints(),
        totalSkillPoints = (GetTotalSkillPoints and GetTotalSkillPoints()) or 0,
        skyshardsCollected = skyshards,
        hasUnreadMail = HasUnreadMail(),
        currencies = {
            gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER),
            alliancePoints = GetCurrencyAmount(CURT_ALLIANCE_POINTS, CURRENCY_LOCATION_CHARACTER),
            telVar = GetCurrencyAmount(CURT_TELVAR_STONES, CURRENCY_LOCATION_CHARACTER),
            writVouchers = GetCurrencyAmount(CURT_WRIT_VOUCHERS, CURRENCY_LOCATION_CHARACTER),
        },
        stats = {
            magicka = GetPlayerStat(STAT_MAGICKA_MAX),
            health = GetPlayerStat(STAT_HEALTH_MAX),
            stamina = GetPlayerStat(STAT_STAMINA_MAX),
            spellDamage = GetPlayerStat(STAT_SPELL_POWER),
            weaponDamage = GetPlayerStat(STAT_POWER),
            spellCrit = GetPlayerStat(STAT_SPELL_CRITICAL),
            weaponCrit = GetPlayerStat(STAT_CRITICAL_STRIKE),
        },
        build = ScanBuildAndSets(),
        cpSetup = ScanChampionPoints(),
        riding = ScanRidingSkills(),
        craftingTraits = ScanCraftingTraits(),
        motifs = ScanMotifs(),
        recipes = ScanRecipes(),
        lorebooks = ScanLorebooks(),
        skillLines = ScanAllSkillLines(),
        armoryBuilds = ScanArmoryBuilds(),
        pvpCampaign = pvpData,
        enlightenedPool = enlightenedPool,
        zoneCompletion = ScanZoneCompletion(),
        cadwell = ScanCadwellAlmanac(),
        companions = companionsMap,
        worn = ScanBag(BAG_WORN),
        backpack = ScanBag(BAG_BACKPACK),
        lastSeen = GetTimeStamp(),
    }
end

function AC:RefreshCharacterInventory()
    local charId = GetCurrentCharacterId()
    local entry = self.savedVars and self.savedVars.characters and self.savedVars.characters[charId]
    if not entry then
        self:CatalogCharacter()
        return
    end

    local bagSize = GetBagSize(BAG_BACKPACK)
    local bagFree = GetNumBagFreeSlots(BAG_BACKPACK)

    entry.name = zo_strformat("<<1>>", GetUnitName("player"))
    entry.bagCapacity = {
        total = bagSize,
        free = bagFree,
        used = bagSize - bagFree,
    }
    entry.currencies = {
        gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER),
        alliancePoints = GetCurrencyAmount(CURT_ALLIANCE_POINTS, CURRENCY_LOCATION_CHARACTER),
        telVar = GetCurrencyAmount(CURT_TELVAR_STONES, CURRENCY_LOCATION_CHARACTER),
        writVouchers = GetCurrencyAmount(CURT_WRIT_VOUCHERS, CURRENCY_LOCATION_CHARACTER),
    }
    entry.build = ScanBuildAndSets()
    entry.worn = ScanBag(BAG_WORN)
    entry.backpack = ScanBag(BAG_BACKPACK)
    entry.secondsPlayed = GetSecondsPlayed()
    entry.lastSeen = GetTimeStamp()
end

--------------------------------------------------------------------------------
-- 7. Account-Wide Catalogers (Bank, Currencies, Chests, Leads, Collectibles)
--------------------------------------------------------------------------------
function AC:CatalogBankAndCurrencies()
    self.savedVars.accountCurrencies = {
        bankGold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_BANK),
        bankAlliancePoints = GetCurrencyAmount(CURT_ALLIANCE_POINTS, CURRENCY_LOCATION_BANK),
        bankTelVar = GetCurrencyAmount(CURT_TELVAR_STONES, CURRENCY_LOCATION_BANK),
        bankWritVouchers = GetCurrencyAmount(CURT_WRIT_VOUCHERS, CURRENCY_LOCATION_BANK),
        transmuteCrystals = GetCurrencyAmount(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT),
        undauntedKeys = GetCurrencyAmount(CURT_UNDAUNTED_KEYS, CURRENCY_LOCATION_ACCOUNT),
        crownGems = GetCurrencyAmount(CURT_CROWN_GEMS, CURRENCY_LOCATION_ACCOUNT),
        sealsOfEndeavor = GetCurrencyAmount(CURT_ENDEAVOR_SEALS, CURRENCY_LOCATION_ACCOUNT),
        eventTickets = GetCurrencyAmount(CURT_EVENT_TICKETS, CURRENCY_LOCATION_ACCOUNT),
        tradeBars = (CURT_TRADE_BARS and GetCurrencyAmount(CURT_TRADE_BARS, CURRENCY_LOCATION_ACCOUNT)) or 0,
        archivalFortunes = (CURT_ARCHIVAL_FORTUNES and GetCurrencyAmount(CURT_ARCHIVAL_FORTUNES, CURRENCY_LOCATION_ACCOUNT)) or 0,
        crowns = (CURT_CROWNS and GetCurrencyAmount(CURT_CROWNS, CURRENCY_LOCATION_ACCOUNT)) or 0,
        imperialFragments = (CURT_IMPERIAL_FRAGMENTS and GetCurrencyAmount(CURT_IMPERIAL_FRAGMENTS, CURRENCY_LOCATION_ACCOUNT)) or 0,
        tomePoints = (CURT_TOME_POINTS and GetCurrencyAmount(CURT_TOME_POINTS, CURRENCY_LOCATION_ACCOUNT)) or 0,
        tomeTokens = (CURT_TOME_TOKENS and GetCurrencyAmount(CURT_TOME_TOKENS, CURRENCY_LOCATION_ACCOUNT)) or 0,
        tomeChallengeRerolls = (CURT_TOME_CHALLENGE_REROLLS and GetCurrencyAmount(CURT_TOME_CHALLENGE_REROLLS, CURRENCY_LOCATION_ACCOUNT)) or 0,
        tomePointCaches = (CURT_TOME_POINT_CACHES and GetCurrencyAmount(CURT_TOME_POINT_CACHES, CURRENCY_LOCATION_ACCOUNT)) or 0,
    }

    local prevBank = self.savedVars.bank or {}
    local mainBagSize = GetBagSize(BAG_BANK)
    local esoPlusBagSize = GetBagSize(BAG_SUBSCRIBER_BANK)

    self.savedVars.bank = {
        mainBank = (mainBagSize > 0) and ScanBag(BAG_BANK) or (prevBank.mainBank or {}),
        esoPlusBank = (esoPlusBagSize > 0) and ScanBag(BAG_SUBSCRIBER_BANK) or (prevBank.esoPlusBank or {}),
    }

    self.savedVars.craftBag = ScanBag(BAG_VIRTUAL)
end

function AC:CatalogHouseChest(bagId, quiet)
    local defaultLabel = HOUSE_CHEST_BAGS[bagId]
    if not defaultLabel then return end
    if GetBagSize(bagId) == 0 then return end

    local collectibleId = GetCollectibleForHouseBankBag(bagId)
    local customName = ""
    if collectibleId > 0 then
        customName = GetCollectibleNickname(collectibleId)
    end
    local displayName = (customName ~= "") and customName or defaultLabel

    self.savedVars.houseChests[bagId] = {
        name = displayName,
        items = ScanBag(bagId),
        lastUpdated = GetTimeStamp(),
    }

    if not quiet then
        d(string.format("[AccountCataloger] Scanned %s (%d items).", displayName, #self.savedVars.houseChests[bagId].items))
    end
end

function AC:CatalogGuildBank()
    if not GetSelectedGuildBankId then return end
    local guildId = GetSelectedGuildBankId()
    if not guildId or guildId == 0 then return end
    local guildName = GetGuildName(guildId)
    if not guildName or guildName == "" then return end
    guildName = zo_strformat("<<1>>", guildName)

    if not self.savedVars.guildBanks then
        self.savedVars.guildBanks = {}
    end

    local items = ScanBag(BAG_GUILDBANK)

    -- If 0 items were scanned, items may still be streaming from the server; retry after 1s
    if #items == 0 then
        zo_callLater(function()
            local retryItems = ScanBag(BAG_GUILDBANK)
            if #retryItems > 0 then
                self.savedVars.guildBanks[guildId] = {
                    guildId = guildId,
                    guildName = guildName,
                    items = retryItems,
                    lastUpdated = GetTimeStamp(),
                }
                d(string.format("[AccountCataloger] Scanned Guild Bank: %s (%d items).", guildName, #retryItems))
            end
        end, 1000)
    end

    if #items > 0 or not self.savedVars.guildBanks[guildId] or not self.savedVars.guildBanks[guildId].items or #self.savedVars.guildBanks[guildId].items == 0 then
        self.savedVars.guildBanks[guildId] = {
            guildId = guildId,
            guildName = guildName,
            items = items,
            lastUpdated = GetTimeStamp(),
        }
    end

    d(string.format("[AccountCataloger] Scanned Guild Bank: %s (%d items).", guildName, #items))
end

--------------------------------------------------------------------------------
-- 4b. Guild Kiosks & Trading House Listings Scanner
--------------------------------------------------------------------------------
function AC:CatalogGuildKiosks()
    if not GetNumGuilds or not GetGuildId then return end
    if not self.savedVars.guildRosterInfo then
        self.savedVars.guildRosterInfo = {}
    end

    local now = GetTimeStamp()
    local seen = {}
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if guildId and guildId > 0 then
            seen[guildId] = true
            local guildName = zo_strformat("<<1>>", GetGuildName(guildId))
            if guildName == "" then guildName = "Guild " .. tostring(guildId) end
            local memberCount = GetNumGuildMembers(guildId)
            local kioskName = ""
            local rawKiosk = GetGuildOwnedKioskInfo(guildId)
            if type(rawKiosk) == "string" and rawKiosk ~= "" then
                kioskName = zo_strformat("<<1>>", rawKiosk)
            end
            local maxSlots = (type(GetMaxTradingHouseListings) == "function" and GetMaxTradingHouseListings()) or 30
            self.savedVars.guildRosterInfo[guildId] = {
                guildId = guildId,
                guildName = guildName,
                memberCount = memberCount,
                kioskName = kioskName,
                maxSlots = maxSlots,
                lastUpdated = now,
            }
        end
    end

    for gId, _ in pairs(self.savedVars.guildRosterInfo) do
        if not seen[gId] then
            self.savedVars.guildRosterInfo[gId] = nil
        end
    end
end

function AC:ScanActiveTradingHouseListings(allowEmpty)
    if not GetSelectedTradingHouseGuildId or not GetNumTradingHouseListings or not GetTradingHouseListingItemInfo then
        return
    end

    local guildId = GetSelectedTradingHouseGuildId()
    if not guildId or guildId == 0 then return end

    self:CatalogGuildKiosks()
    if not self.savedVars.tradingListings then
        self.savedVars.tradingListings = {}
    end

    local guildName = zo_strformat("<<1>>", GetGuildName(guildId))
    if guildName == "" then guildName = "Guild " .. tostring(guildId) end
    local kioskName = ""
    local rawKiosk = GetGuildOwnedKioskInfo(guildId)
    if type(rawKiosk) == "string" and rawKiosk ~= "" then
        kioskName = zo_strformat("<<1>>", rawKiosk)
    end

    local maxSlots = (type(GetMaxTradingHouseListings) == "function" and GetMaxTradingHouseListings()) or 30
    local numListings = GetNumTradingHouseListings()
    if numListings == 0 and not allowEmpty and self.savedVars.tradingListings[guildId] and self.savedVars.tradingListings[guildId].listings and #self.savedVars.tradingListings[guildId].listings > 0 then
        return
    end

    local now = GetTimeStamp()
    local listings = {}
    for idx = 1, numListings do
        local _, itemName, quality, stackCount, sellerName, timeRemaining, purchasePrice, currencyType, itemUniqueId, purchasePricePerUnit = GetTradingHouseListingItemInfo(idx)
        if itemName and itemName ~= "" then
            local itemLink = GetTradingHouseListingItemLink(idx)
            local itemId = (itemLink ~= "") and GetItemLinkItemId(itemLink) or 0
            local itemType, specType = 0, 0
            if itemLink ~= "" then
                itemType, specType = GetItemLinkItemType(itemLink)
            end
            local catName = "Listed Item"
            if itemType > 0 then
                local strCat = zo_strformat("<<1>>", GetString("SI_ITEMTYPE", itemType))
                if strCat ~= "" then
                    catName = strCat
                end
            end
            local qty = (stackCount and stackCount > 0) and stackCount or 1
            local totalPrice = purchasePrice or 0
            local unitPrice = (purchasePricePerUnit and purchasePricePerUnit > 0) and purchasePricePerUnit or math.floor(totalPrice / qty)
            local remSec = timeRemaining or 0

            table.insert(listings, {
                index = idx,
                id = itemId,
                name = zo_strformat("<<1>>", itemName),
                quality = quality or 1,
                stackCount = qty,
                sellerName = sellerName or "",
                unitPrice = unitPrice,
                purchasePrice = totalPrice,
                currencyType = currencyType or 0,
                timeRemaining = remSec,
                expiresAt = now + remSec,
                itemType = itemType or 0,
                specializedItemType = specType or 0,
                category = catName,
                link = itemLink,
                uniqueId = tostring(itemUniqueId or idx),
            })
        end
    end

    self.savedVars.tradingListings[guildId] = {
        guildId = guildId,
        guildName = guildName,
        kioskName = kioskName,
        maxSlots = maxSlots,
        scannedAt = now,
        listings = listings,
    }
    self.savedVars.lastUpdated = now
end

local ANTIQUITY_QUALITY_LABELS = {
    [1] = "Simple",
    [2] = "Intermediate",
    [3] = "Advanced",
    [4] = "Master",
    [5] = "Ultimate",
}

local function FormatAntiquityDifficulty(quality)
    local label = zo_strformat("<<1>>", GetString("SI_ANTIQUITYQUALITY", quality))
    if label == "" then
        label = ANTIQUITY_QUALITY_LABELS[quality] or "Standard"
    end
    return label
end

function AC:CatalogAntiquityLeads()
    local activeLeads = {}
    local antiquityId = GetNextAntiquityId(nil)

    while antiquityId do
        if DoesAntiquityHaveLead(antiquityId) then
            local remainingSec = GetAntiquityLeadTimeRemainingSeconds(antiquityId)
            local zoneId = GetAntiquityZoneId(antiquityId)
            local quality = GetAntiquityQuality(antiquityId)

            table.insert(activeLeads, {
                id = antiquityId,
                name = zo_strformat("<<1>>", GetAntiquityName(antiquityId)),
                zone = zo_strformat("<<1>>", GetZoneNameById(zoneId)),
                difficulty = FormatAntiquityDifficulty(quality),
                numRecovered = GetNumAntiquitiesRecovered(antiquityId),
                expiresAt = GetTimeStamp() + (remainingSec or 0),
            })
        end
        antiquityId = GetNextAntiquityId(antiquityId)
    end

    self.savedVars.antiquityLeads = activeLeads
end

function AC:CatalogAntiquitiesCodex()
    local codexEntries = {}
    local totalEntries = 0
    local startedEntries = 0
    local masteredEntries = 0
    local recoveredTotal = 0

    local antiquityId = GetNextAntiquityId(nil)
    while antiquityId do
        totalEntries = totalEntries + 1

        local recovered = GetNumAntiquitiesRecovered(antiquityId)
        local loreTotal = GetNumAntiquityLoreEntries(antiquityId)
        local loreAcquired = GetNumAntiquityLoreEntriesAcquired(antiquityId)
        local hasLead = DoesAntiquityHaveLead(antiquityId)

        if recovered > 0 or loreAcquired > 0 then startedEntries = startedEntries + 1 end
        if (loreTotal > 0 and loreAcquired >= loreTotal) or (loreTotal == 0 and recovered >= 3) then
            masteredEntries = masteredEntries + 1
        end
        recoveredTotal = recoveredTotal + recovered

        if recovered > 0 or loreAcquired > 0 or hasLead then
            local name = zo_strformat("<<1>>", GetAntiquityName(antiquityId))
            local zoneId = GetAntiquityZoneId(antiquityId)
            local zoneName = (zoneId > 0) and zo_strformat("<<1>>", GetZoneNameById(zoneId)) or ""
            local quality = GetAntiquityQuality(antiquityId)

            local setName = ""
            local antData = ANTIQUITY_DATA_MANAGER:GetAntiquityData(antiquityId)
            local setData = antData and antData:GetAntiquitySetData()
            if setData then
                setName = zo_strformat("<<1>>", setData:GetName())
            end

            table.insert(codexEntries, {
                id = antiquityId,
                name = name,
                zone = zoneName,
                difficulty = FormatAntiquityDifficulty(quality),
                setName = setName,
                numRecovered = recovered,
                loreAcquired = loreAcquired,
                loreTotal = loreTotal,
                hasLead = hasLead or nil,
            })
        end

        antiquityId = GetNextAntiquityId(antiquityId)
    end

    self.savedVars.antiquityCodex = {
        summary = {
            totalEntries = totalEntries,
            startedEntries = startedEntries,
            masteredEntries = masteredEntries,
            recoveredTotal = recoveredTotal,
        },
        entries = codexEntries,
    }
end

function AC:CatalogSetCollections()
    local sets = {}
    local totalUnlocked = 0
    local totalPiecesAll = 0
    local completedSets = 0

    local function RecordSetData(setId, setData)
        local setName = ""
        local catName = ""
        local numPieces = 0
        local unlockedCount = 0

        if setData then
            if setData.GetFormattedName then
                setName = setData:GetFormattedName()
            elseif setData.GetRawName then
                setName = zo_strformat("<<1>>", setData:GetRawName())
            end
            local catData = setData.GetCategoryData and setData:GetCategoryData()
            if catData and catData.GetFormattedName then
                catName = catData:GetFormattedName()
            end
            if setData.GetNumPieces then
                numPieces = setData:GetNumPieces() or 0
            end
            if setData.GetNumUnlockedPieces then
                unlockedCount = setData:GetNumUnlockedPieces() or 0
            end
        end

        if setName == "" then
            setName = zo_strformat("<<1>>", GetItemSetName(setId))
        end
        if numPieces == 0 then
            numPieces = GetNumItemSetCollectionSlots(setId)
            if numPieces > 0 then
                for p = 1, numPieces do
                    local pieceId = GetItemSetCollectionPieceInfo(setId, p)
                    if pieceId and IsItemSetCollectionPieceUnlocked(pieceId) then
                        unlockedCount = unlockedCount + 1
                    end
                end
            end
        end

        if setName ~= "" and numPieces > 0 then
            totalUnlocked = totalUnlocked + unlockedCount
            totalPiecesAll = totalPiecesAll + numPieces
            if unlockedCount >= numPieces then
                completedSets = completedSets + 1
            end

            local bonuses = {}
            local hasSet, _, numBonuses = GetItemSetInfo(setId)
            if hasSet and numBonuses and numBonuses > 0 then
                for b = 1, numBonuses do
                    local piecesReq, bonusDesc, isPerfected = GetItemSetBonusInfo(setId, b)
                    if bonusDesc and bonusDesc ~= "" then
                        local cleanDesc = zo_strformat("<<1>>", bonusDesc)
                        cleanDesc = string.gsub(cleanDesc, "|c%x%x%x%x%x%x", "")
                        cleanDesc = string.gsub(cleanDesc, "|r", "")
                        table.insert(bonuses, {
                            pieces = piecesReq or 0,
                            text = cleanDesc,
                            perfected = isPerfected or nil,
                        })
                    end
                end
            end

            table.insert(sets, {
                id = setId,
                name = setName,
                category = catName,
                unlocked = unlockedCount,
                total = numPieces,
                complete = (unlockedCount >= numPieces) or nil,
                bonuses = (#bonuses > 0) and bonuses or nil,
            })
        end
    end

    local mgr = ITEM_SET_COLLECTIONS_DATA_MANAGER
    if mgr and mgr.ItemSetCollectionIterator then
        for setId, setData in mgr:ItemSetCollectionIterator() do
            RecordSetData(setId, setData)
        end
    else
        local setId = GetNextItemSetCollectionId(nil)
        while setId do
            local setData = mgr and mgr.GetItemSetCollectionData and mgr:GetItemSetCollectionData(setId)
            RecordSetData(setId, setData)
            setId = GetNextItemSetCollectionId(setId)
        end
    end

    self.savedVars.setCollections = {
        summary = {
            unlockedPieces = totalUnlocked,
            totalPieces = totalPiecesAll,
            completedSets = completedSets,
            totalSets = #sets,
        },
        sets = sets,
    }
end

function AC:CatalogTribute()
    local rank = GetTributePlayerClubRank and GetTributePlayerClubRank() or 0
    local xp, nextXp = 0, 0
    if GetTributePlayerExperienceInCurrentClubRank then
        xp, nextXp = GetTributePlayerExperienceInCurrentClubRank()
    end

    self.savedVars.tribute = {
        clubRank = rank,
        clubRankName = zo_strformat("<<1>>", GetString("SI_TRIBUTECLUBRANK", rank)),
        currentXp = xp or 0,
        nextRankXp = nextXp or 0,
        scannedAt = GetTimeStamp(),
    }
end

--------------------------------------------------------------------------------
-- 7c-2. Season Tomes (Tamriel Tomes Tiers & Rewards Scanner)
--------------------------------------------------------------------------------
function AC:CatalogSeasonTomes()
    if (IsTamrielTomesEnabled and IsTamrielTomesEnabled() == false) or not TAMRIEL_TOMES_MANAGER or not ZO_TamrielTomeData then
        return
    end

    local function CleanText(str)
        if not str or str == "" then return "" end
        local s = zo_strformat("<<1>>", str)
        s = string.gsub(s, "|c%x%x%x%x%x%x", "")
        s = string.gsub(s, "|r", "")
        return s
    end

    local function TryBoolMethod(obj, names)
        if not obj then return nil end
        for _, mName in ipairs(names) do
            local fn = obj[mName]
            if type(fn) == "function" then
                local val = fn(obj)
                if val ~= nil then
                    return val == true
                end
            end
        end
        return nil
    end

    local function ResolveRewardMeta(rewardId, qty)
        local rName = ""
        local rTypeName = "Reward"
        local rQuality = 1

        local info = REWARDS_MANAGER:GetInfoForReward(rewardId, qty)
        if info then
            rName = CleanText(info.formattedName or info.name or "")
            if info.displayQuality then rQuality = info.displayQuality end
        end

        local rt = GetRewardType(rewardId)
        if rt then
            local strType = GetString("SI_REWARDENTRYTYPE", rt)
            if strType ~= "" then
                rTypeName = CleanText(strType)
            end
        end

        if rName == "" and type(GetChoiceRewardDisplayName) == "function" then
            rName = CleanText(GetChoiceRewardDisplayName(rewardId))
        end
        if rName == "" and type(GetCollectibleRewardCollectibleId) == "function" then
            local cid = GetCollectibleRewardCollectibleId(rewardId)
            if cid and cid > 0 then
                rName = CleanText(GetCollectibleName(cid))
                rTypeName = "Collectible"
            end
        end
        if rName == "" and type(GetAddCurrencyRewardInfo) == "function" then
            local curt = GetAddCurrencyRewardInfo(rewardId)
            if curt and curt > 0 then
                rName = CleanText(GetCurrencyName(curt, false, false))
                rTypeName = "Currency"
            end
        end
        if rName == "" and type(GetItemRewardItemLink) == "function" then
            local link = GetItemRewardItemLink(rewardId)
            if link and link ~= "" then
                rName = CleanText(GetItemLinkName(link))
                rTypeName = "Item"
            end
        end

        if rName == "" then
            rName = "Reward #" .. tostring(rewardId or 0)
        end
        return rName, rTypeName, rQuality
    end

    local tomeIds = TAMRIEL_TOMES_MANAGER:GetActiveTomeIds()
    if type(tomeIds) ~= "table" then return end

    local scannedTomes = {}
    for _, tomeId in pairs(tomeIds) do
        local zoTomeData = ZO_TamrielTomeData:New(tomeId)
        if zoTomeData then
            local rewardTrackId = zoTomeData.rewardTrackId
            local baseTiers = (zoTomeData.GetNumBaseTiers and zoTomeData:GetNumBaseTiers()) or 0
            local bonusTiers = (zoTomeData.GetNumBonusTiers and zoTomeData:GetNumBonusTiers()) or 0
            local totalTiers = (zoTomeData.GetNumTotalTiers and zoTomeData:GetNumTotalTiers()) or (baseTiers + bonusTiers)
            local displayName = CleanText((zoTomeData.GetDisplayName and zoTomeData:GetDisplayName()) or ("Season Tome " .. tostring(tomeId)))
            local endTime = (zoTomeData.GetEndTime and zoTomeData:GetEndTime()) or 0
            local isPremium = TryBoolMethod(zoTomeData, { "IsPremiumUnlocked", "HasPurchasedPremium", "IsPremiumOwned", "IsOwned" }) or false

            local featuredSet = {}
            local featuredCount = (zoTomeData.GetNumFeaturedRewards and zoTomeData:GetNumFeaturedRewards()) or 0
            for fIdx = 1, featuredCount do
                if zoTomeData.GetFeaturedRewardInfo then
                    local fTier, fComp, fRewardIdx = zoTomeData:GetFeaturedRewardInfo(fIdx)
                    if fTier then
                        featuredSet[string.format("%d:%d:%d", fTier, fComp or 0, fRewardIdx or 0)] = true
                    end
                end
            end

            local rewards = {}
            local compPrimary = REWARD_TRACK_COMPONENT_PRIMARY or 1
            local compSecondary = REWARD_TRACK_COMPONENT_SECONDARY or 2

            local function ScanTrackComponent(tier, comp, trackLabel, tierCost)
                if not GetNumRewardsAtRewardTrackTier or not ZO_TamrielTomesRewardData then return end
                local count = GetNumRewardsAtRewardTrackTier(rewardTrackId, tier, comp)
                if not count or count <= 0 then return end

                for rIdx = 1, count do
                    local zoReward = ZO_TamrielTomesRewardData:New(tomeId, rewardTrackId, tier, comp, rIdx)
                    if zoReward then
                        local rId = zoReward.rewardId or 0
                        local rQty = zoReward.rewardQuantity or 1
                        local rName, rTypeName, rQual = ResolveRewardMeta(rId, rQty)
                        local qual = zoReward.rewardDisplayQuality or rQual or 1
                        local claimed = TryBoolMethod(zoReward, { "IsClaimed", "HasClaimed" })
                        if claimed == nil and zoReward.isClaimed ~= nil then claimed = zoReward.isClaimed == true end
                        local unlocked = TryBoolMethod(zoReward, { "IsUnlocked", "IsAvailable", "CanClaim" })
                        if unlocked == nil and zoReward.isUnlocked ~= nil then unlocked = zoReward.isUnlocked == true end
                        if unlocked == nil then
                            unlocked = TryBoolMethod(zoTomeData, { "IsTierUnlocked" }) or false
                        end

                        table.insert(rewards, {
                            tier = tier,
                            track = trackLabel,
                            isBonusTier = (tier > baseTiers) or nil,
                            isFeatured = featuredSet[string.format("%d:%d:%d", tier, comp, rIdx)] or nil,
                            isRepeatable = zoReward.isInfinitelyRepeatable or nil,
                            rewardId = rId,
                            name = rName,
                            rewardType = rTypeName,
                            quantity = rQty,
                            quality = qual,
                            tierCost = tierCost or 0,
                            rewardCost = zoReward.rewardCost or 0,
                            claimed = claimed or nil,
                            unlocked = unlocked or nil,
                        })
                    end
                end
            end

            for tier = 1, totalTiers do
                local tierCost = (zoTomeData.GetCostToProgressToTier and zoTomeData:GetCostToProgressToTier(tier)) or 0
                ScanTrackComponent(tier, compPrimary, "Primary", tierCost)
                ScanTrackComponent(tier, compSecondary, "Secondary", tierCost)
            end

            table.insert(scannedTomes, {
                tomeId = tomeId,
                name = displayName,
                endTime = endTime,
                baseTiers = baseTiers,
                bonusTiers = bonusTiers,
                totalTiers = totalTiers,
                isPremium = isPremium or nil,
                featuredCount = featuredCount,
                rewards = rewards,
            })
        end
    end

    self.savedVars.seasonTomes = {
        scannedAt = GetTimeStamp(),
        tomes = scannedTomes,
    }
end

function AC:CatalogCollectibles()
    local unlocked = {}
    local seenIds = {}

    local function AddCollectible(id, name, category, catType, catTypeName, nickname, isFavorite, isActive, hint, isPrimary, zone)
        if not id or id == 0 or seenIds[id] then return end
        seenIds[id] = true

        local cleanName = zo_strformat("<<1>>", name or GetCollectibleName(id))
        if cleanName == "" then return end

        local cleanCatType = catType or GetCollectibleCategoryType(id)
        local cleanCatTypeName = catTypeName
        if (not cleanCatTypeName or cleanCatTypeName == "") and cleanCatType > 0 then
            cleanCatTypeName = zo_strformat("<<1>>", GetString("SI_COLLECTIBLECATEGORYTYPE", cleanCatType))
        end

        local cleanNick = nickname
        if not cleanNick or cleanNick == "" then
            cleanNick = GetCollectibleNickname(id)
        end

        local cleanFav = isFavorite
        if cleanFav == nil then
            cleanFav = IsCollectibleFavorite(id)
        end

        local cleanAct = isActive
        if cleanAct == nil then
            cleanAct = IsCollectibleActive(id)
        end

        local cleanHint = hint
        if not cleanHint or cleanHint == "" then
            cleanHint = zo_strformat("<<1>>", GetCollectibleHint(id))
        end

        local cleanPrimary = isPrimary
        local cleanZone = zone
        if cleanCatType == COLLECTIBLE_CATEGORY_TYPE_HOUSE then
            if cleanPrimary == nil and GetHousingPrimaryHouse then
                cleanPrimary = (GetHousingPrimaryHouse() == id)
            end
            if not cleanZone and GetHouseFoundInZoneId and GetZoneNameById then
                local zoneId = GetHouseFoundInZoneId(id)
                if zoneId and zoneId > 0 then
                    cleanZone = zo_strformat("<<1>>", GetZoneNameById(zoneId))
                end
            end
        end

        table.insert(unlocked, {
            id = id,
            name = cleanName,
            category = category or "",
            categoryType = cleanCatType,
            categoryTypeName = cleanCatTypeName or "",
            nickname = (cleanNick ~= "") and cleanNick or nil,
            isFavorite = cleanFav or nil,
            isActive = cleanAct or nil,
            hint = (cleanHint ~= "") and cleanHint or nil,
            isPrimary = cleanPrimary or nil,
            zone = cleanZone or nil,
        })
    end

    -- Path 1: Use modern ZO_COLLECTIBLE_DATA_MANAGER
    local allCollectibles = ZO_COLLECTIBLE_DATA_MANAGER:GetAllCollectibleDataObjects()
    if allCollectibles and #allCollectibles > 0 then
            for _, cData in ipairs(allCollectibles) do
                if cData and cData:IsUnlocked() then
                    local id = cData:GetId()
                    local name = cData:GetName()
                    local catType = cData:GetCategoryType()
                    local catTypeName = zo_strformat("<<1>>", GetString("SI_COLLECTIBLECATEGORYTYPE", catType))

                    local catName = ""
                    local categoryData = cData.GetCategoryData and cData:GetCategoryData()
                    if categoryData then
                        local parentData = categoryData.GetParentData and categoryData:GetParentData()
                        if parentData then
                            catName = zo_strformat("<<1>> - <<2>>", parentData:GetName(), categoryData:GetName())
                        else
                            catName = zo_strformat("<<1>>", categoryData:GetName())
                        end
                    end

                    local nickname = (cData.GetNickname and cData:GetNickname()) or ""
                    local isFav = cData.IsFavorite and cData:IsFavorite()
                    local isAct = cData.IsActive and cData:IsActive()
                    local hint = (cData.GetHint and cData:GetHint()) or ""

                    local isPrimary = nil
                    local zone = nil
                    if catType == COLLECTIBLE_CATEGORY_TYPE_HOUSE then
                        isPrimary = (GetHousingPrimaryHouse and GetHousingPrimaryHouse() == id)
                        if cData.GetFormattedHouseLocation then
                            zone = cData:GetFormattedHouseLocation()
                        elseif GetHouseFoundInZoneId and GetZoneNameById then
                            local zoneId = GetHouseFoundInZoneId(id)
                            if zoneId and zoneId > 0 then
                                zone = zo_strformat("<<1>>", GetZoneNameById(zoneId))
                            end
                        end
                    end

                    AddCollectible(id, name, catName, catType, catTypeName, nickname, isFav, isAct, hint, isPrimary, zone)
                end
            end
        end
    -- Path 2: Category and subcategory fallback iteration
    if #unlocked == 0 then
        local numCats = GetNumCollectibleCategories()
        for catIndex = 1, numCats do
            local catName, numSubCats, numCollectibles = GetCollectibleCategoryInfo(catIndex)
            local formattedCatName = zo_strformat("<<1>>", catName or "")

            for colIndex = 1, (numCollectibles or 0) do
                local id = GetCollectibleId(catIndex, nil, colIndex)
                if not id or id == 0 then
                    id = GetCollectibleId(catIndex, 0, colIndex)
                end
                if id and id > 0 and IsCollectibleUnlocked(id) then
                    AddCollectible(id, nil, formattedCatName)
                end
            end

            for subIndex = 1, (numSubCats or 0) do
                local subName, subNumCollectibles = GetCollectibleSubCategoryInfo(catIndex, subIndex)
                local fullCatPath = formattedCatName .. " - " .. zo_strformat("<<1>>", subName or "")
                for colIndex = 1, (subNumCollectibles or 0) do
                    local id = GetCollectibleId(catIndex, subIndex, colIndex)
                    if id and id > 0 and IsCollectibleUnlocked(id) then
                        AddCollectible(id, nil, fullCatPath)
                    end
                end
            end
        end
    end

    self.savedVars.collectibles = unlocked
end

--------------------------------------------------------------------------------
-- 7b. Achievements Cataloger (Total Points, Categories, Completed Achievements)
--------------------------------------------------------------------------------
function AC:CatalogAchievements()
    local totalPoints = (GetTotalAchievementPoints and GetTotalAchievementPoints()) or 0
    local earnedPoints = (GetEarnedAchievementPoints and GetEarnedAchievementPoints()) or 0

    local categories = {}
    local completedList = {}
    local inProgressList = {}
    local completedCount = 0
    local totalAchievementsCount = 0

    local function InspectPartialProgress(achId)
        local earnedSteps = 0
        local requiredSteps = 0
        local numCriteria = GetAchievementNumCriteria(achId)
        for cIdx = 1, numCriteria do
            local _, numComp, numReq = GetAchievementCriterion(achId, cIdx)
            earnedSteps = earnedSteps + (tonumber(numComp) or 0)
            requiredSteps = requiredSteps + (tonumber(numReq) or 0)
        end
        return earnedSteps, requiredSteps
    end

    local numCats = GetNumAchievementCategories()
    for catIdx = 1, numCats do
        local catName, numSubCats, numAchievements, catEarned, catTotal = GetAchievementCategoryInfo(catIdx)
        local cleanCatName = zo_strformat("<<1>>", catName or "")
        local catCompleted = 0
        local catTotalAch = 0

        -- Process root achievements (subCategoryIndex = nil or 0)
        for achIdx = 1, (numAchievements or 0) do
            local achId = GetAchievementId(catIdx, nil, achIdx)
            if not achId or achId == 0 then
                achId = GetAchievementId(catIdx, 0, achIdx)
            end
            if achId and achId > 0 then
                catTotalAch = catTotalAch + 1
                totalAchievementsCount = totalAchievementsCount + 1
                local name, desc, points, icon, completed, date, time = GetAchievementInfo(achId)
                if completed then
                    completedCount = completedCount + 1
                    catCompleted = catCompleted + 1
                    table.insert(completedList, {
                        id = achId,
                        name = zo_strformat("<<1>>", name or ""),
                        category = cleanCatName,
                        subCategory = "General",
                        points = points or 0,
                        description = zo_strformat("<<1>>", desc or ""),
                        date = date,
                        time = time,
                    })
                else
                    local earnedSteps, requiredSteps = InspectPartialProgress(achId)
                    if earnedSteps > 0 and requiredSteps > 0 then
                        table.insert(inProgressList, {
                            id = achId,
                            name = zo_strformat("<<1>>", name or ""),
                            category = cleanCatName,
                            subCategory = "General",
                            points = points or 0,
                            description = zo_strformat("<<1>>", desc or ""),
                            current = earnedSteps,
                            required = requiredSteps,
                            percent = math.floor((earnedSteps * 100) / requiredSteps),
                        })
                    end
                end
            end
        end

        -- Process subcategories
        for subIdx = 1, (numSubCats or 0) do
            local subName, subNumAch, subEarned, subTotal = GetAchievementSubCategoryInfo(catIdx, subIdx)
            local cleanSubName = zo_strformat("<<1>>", subName or "")
            for achIdx = 1, (subNumAch or 0) do
                local achId = GetAchievementId(catIdx, subIdx, achIdx)
                if achId and achId > 0 then
                    catTotalAch = catTotalAch + 1
                    totalAchievementsCount = totalAchievementsCount + 1
                    local name, desc, points, icon, completed, date, time = GetAchievementInfo(achId)
                    if completed then
                        completedCount = completedCount + 1
                        catCompleted = catCompleted + 1
                        table.insert(completedList, {
                            id = achId,
                            name = zo_strformat("<<1>>", name or ""),
                            category = cleanCatName,
                            subCategory = cleanSubName,
                            points = points or 0,
                            description = zo_strformat("<<1>>", desc or ""),
                            date = date,
                            time = time,
                        })
                    else
                        local earnedSteps, requiredSteps = InspectPartialProgress(achId)
                        if earnedSteps > 0 and requiredSteps > 0 then
                            table.insert(inProgressList, {
                                id = achId,
                                name = zo_strformat("<<1>>", name or ""),
                                category = cleanCatName,
                                subCategory = cleanSubName,
                                points = points or 0,
                                description = zo_strformat("<<1>>", desc or ""),
                                current = earnedSteps,
                                required = requiredSteps,
                                percent = math.floor((earnedSteps * 100) / requiredSteps),
                            })
                        end
                    end
                end
            end
        end

        table.insert(categories, {
            name = cleanCatName,
            earnedPoints = catEarned or 0,
            totalPoints = catTotal or 0,
            completedCount = catCompleted,
            totalCount = catTotalAch,
        })
    end

    self.savedVars.achievements = {
        summary = {
            earnedPoints = earnedPoints,
            totalPoints = totalPoints,
            completedCount = completedCount,
            totalCount = totalAchievementsCount,
            inProgressCount = #inProgressList,
        },
        categories = categories,
        completed = completedList,
        inProgress = inProgressList,
    }
end

--------------------------------------------------------------------------------
-- 7c. Titles Cataloger
--------------------------------------------------------------------------------
function AC:CatalogTitles()
    local titles = {}
    local numTitles = (GetNumTitles and GetNumTitles()) or 0
    local curIndex = (GetCurrentTitleIndex and GetCurrentTitleIndex()) or 0
    local currentTitle = ""
    for i = 1, numTitles do
        local titleName = zo_strformat("<<1>>", (GetTitle and GetTitle(i)) or "")
        if titleName and titleName ~= "" then
            local isCurrent = (i == curIndex)
            if isCurrent then currentTitle = titleName end
            table.insert(titles, {
                index = i,
                name = titleName,
                isCurrent = isCurrent,
            })
        end
    end
    self.savedVars.titles = titles
    return titles
end

--------------------------------------------------------------------------------
-- 7d. Furnishings Cataloger (Bank, Craft Bag, Storage Chests, Guild Banks, Bags)
--------------------------------------------------------------------------------
function AC:CatalogFurnishings()
    local furnishings = {}

    local function checkItem(item, loc)
        if not item then return end
        local isFurn = false
        if ITEMTYPE_FURNISHING and item.itemType == ITEMTYPE_FURNISHING then
            isFurn = true
        elseif item.category then
            local lowCat = string.lower(item.category)
            if lowCat == "furnishing" or lowCat == "furnishings" then
                isFurn = true
            end
        end

        if isFurn then
            table.insert(furnishings, {
                id = item.id,
                name = item.name,
                count = item.count or 1,
                quality = item.quality or 1,
                link = item.link,
                location = loc,
                category = item.category or "Furnishing",
            })
        end
    end

    -- Scan Main Bank & ESO Plus Bank
    local bankData = self.savedVars.bank or {}
    for _, item in ipairs(bankData.mainBank or {}) do
        checkItem(item, "Main Bank")
    end
    for _, item in ipairs(bankData.esoPlusBank or {}) do
        checkItem(item, "ESO Plus Bank")
    end

    -- Scan Craft Bag (in case special furnishings reside there)
    for _, item in ipairs(self.savedVars.craftBag or {}) do
        checkItem(item, "Craft Bag")
    end

    -- Scan House Chests
    for bagId, chestData in pairs(self.savedVars.houseChests or {}) do
        local chestName = (type(chestData) == "table" and chestData.name) or HOUSE_CHEST_BAGS[bagId] or ("Chest " .. tostring(bagId))
        local chestItems = (type(chestData) == "table" and chestData.items) or chestData or {}
        for _, item in ipairs(chestItems) do
            checkItem(item, "House Chest: " .. chestName)
        end
    end

    -- Scan Guild Banks
    for gId, gbData in pairs(self.savedVars.guildBanks or {}) do
        if type(gbData) == "table" and gbData.items then
            local gName = gbData.guildName or ("Guild " .. tostring(gId))
            for _, item in ipairs(gbData.items) do
                checkItem(item, "Guild Bank: " .. gName)
            end
        end
    end

    -- Scan Character Backpacks
    for _, charData in pairs(self.savedVars.characters or {}) do
        local charName = charData.name or "Character"
        for _, item in ipairs(charData.backpack or {}) do
            checkItem(item, charName .. " (Backpack)")
        end
    end

    self.savedVars.furnishings = furnishings
    return furnishings
end

--------------------------------------------------------------------------------
-- 7e. Placed Housing Furnishings & Limit Scanner (Current Owned House)
--------------------------------------------------------------------------------
function AC:CatalogPlacedFurnishings()
    local houseId = GetCurrentZoneHouseId()
    if not houseId or houseId == 0 then
        return
    end

    if HOUSING_EDITOR_STATE:IsLocalPlayerHouseOwner() ~= true then
        return
    end

    if not self.savedVars.placedFurnishings then self.savedVars.placedFurnishings = {} end
    if not self.savedVars.houseLimits then self.savedVars.houseLimits = {} end

    local houseCollectibleId = GetCollectibleIdForHouse(houseId)
    if (not houseCollectibleId or houseCollectibleId == 0) and type(HOUSING_EDITOR_STATE.GetHouseCollectibleId) == "function" then
        houseCollectibleId = HOUSING_EDITOR_STATE:GetHouseCollectibleId() or 0
    end
    local houseName = ""
    if houseCollectibleId and houseCollectibleId > 0 then
        houseName = zo_strformat("<<1>>", GetCollectibleName(houseCollectibleId))
    end
    local zoneId = GetHouseZoneId(houseId)
    local zoneName = (zoneId > 0) and zo_strformat("<<1>>", GetZoneNameById(zoneId)) or ""
    if houseName == "" then
        houseName = (zoneName ~= "") and zoneName or ("House " .. tostring(houseId))
    end

    local breakdown = {}
    local totalPlaced = 0
    local totalLimit = 0
    for limitType = HOUSING_FURNISHING_LIMIT_TYPE_ITERATION_BEGIN, HOUSING_FURNISHING_LIMIT_TYPE_ITERATION_END do
        local limit = GetHouseFurnishingPlacementLimit(houseId, limitType)
        local placed = GetNumHouseFurnishingsPlaced(limitType)
        local label = zo_strformat("<<1>>", GetString("SI_HOUSINGFURNISHINGLIMITTYPE", limitType))
        if label == "" then label = "Limit " .. tostring(limitType) end
        totalPlaced = totalPlaced + placed
        totalLimit = totalLimit + limit
        if limit > 0 or placed > 0 then
            table.insert(breakdown, {
                limitType = limitType,
                label = label,
                placed = placed,
                limit = limit,
            })
        end
    end

    local aggList = {}
    local aggByKey = {}
    local rawItemCount = 0

    local furnitureId = GetNextPlacedHousingFurnitureId(nil)
    while furnitureId ~= nil do
        rawItemCount = rawItemCount + 1
        local rawName, _, furnDataId = GetPlacedHousingFurnitureInfo(furnitureId)
        local cleanName = zo_strformat("<<1>>", rawName or "")
        if cleanName ~= "" then
            local quality = (type(GetPlacedHousingFurnitureDisplayQuality) == "function" and GetPlacedHousingFurnitureDisplayQuality(furnitureId))
                or (type(GetPlacedHousingFurnitureQuality) == "function" and GetPlacedHousingFurnitureQuality(furnitureId))
                or 1

            local itemLink, collectibleLink = GetPlacedFurnitureLink(furnitureId)
            itemLink = itemLink or ""
            collectibleLink = collectibleLink or ""

            local itemId = (itemLink ~= "") and GetItemLinkItemId(itemLink) or 0
            local colId = (collectibleLink ~= "") and GetCollectibleIdFromLink(collectibleLink) or 0
            local bound = (colId > 0) or (itemLink ~= "" and IsItemLinkBound(itemLink))
            local catName = "Placed Furnishing"
            if furnDataId and furnDataId > 0 then
                local categoryId = GetFurnitureDataInfo(furnDataId)
                if categoryId and categoryId > 0 then
                    local resolvedCat = GetFurnitureCategoryInfo(categoryId)
                    if resolvedCat and resolvedCat ~= "" then
                        catName = zo_strformat("<<1>>", resolvedCat)
                    end
                end
            end
            if colId > 0 and catName == "Placed Furnishing" then
                catName = "Collectible"
            end

            local aggKey = string.format("%d|%d|%s|%d|%s", itemId or 0, colId or 0, cleanName, quality, bound and "1" or "0")
            local existing = aggByKey[aggKey]
            if existing then
                existing.count = existing.count + 1
            else
                local entry = {
                    id = itemId or 0,
                    collectibleId = (colId and colId > 0) and colId or nil,
                    furnitureDataId = (furnDataId and furnDataId > 0) and furnDataId or nil,
                    name = cleanName,
                    count = 1,
                    quality = quality,
                    bound = bound,
                    link = (itemLink ~= "") and itemLink or collectibleLink,
                    category = catName,
                    location = "House: " .. houseName,
                }
                aggByKey[aggKey] = entry
                table.insert(aggList, entry)
            end
        end

        furnitureId = GetNextPlacedHousingFurnitureId(furnitureId)
    end

    if totalPlaced == 0 and rawItemCount > 0 then
        totalPlaced = rawItemCount
    end

    local nowTs = GetTimeStamp()
    self.savedVars.houseLimits[houseId] = {
        houseId = houseId,
        collectibleId = houseCollectibleId,
        houseName = houseName,
        zone = zoneName,
        totalPlaced = totalPlaced,
        totalLimit = totalLimit,
        breakdown = breakdown,
        lastUpdated = nowTs,
    }
    self.savedVars.placedFurnishings[houseId] = {
        houseId = houseId,
        collectibleId = houseCollectibleId,
        houseName = houseName,
        zone = zoneName,
        totalPlaced = rawItemCount,
        items = aggList,
        lastUpdated = nowTs,
    }
end

--------------------------------------------------------------------------------
-- 7f. Scribing, Live Activities, Daily Login, Infinite Archive & Mailbox
--------------------------------------------------------------------------------
function AC:CatalogScribing()
    if not self.savedVars.scribing then self.savedVars.scribing = {} end
    local grimoires = {}
    local scripts = {}

    local abilities = SCRIBING_DATA_MANAGER:GetSortedBySkillTypeCraftedAbilityData() or {}
    for _, abData in ipairs(abilities) do
        if abData then
            local id = abData:GetId()
            local name = abData:GetFormattedName()
            local unlocked = abData:IsUnlocked() == true
            local skillLineName = ""
            if type(abData.GetSkillLineData) == "function" then
                local sl = abData:GetSkillLineData()
                if sl then
                    skillLineName = zo_strformat("<<1>>", sl:GetName())
                end
            elseif type(abData.GetSkillType) == "function" then
                local skillType = abData:GetSkillType()
                if skillType and skillType > 0 then
                    skillLineName = zo_strformat("<<1>>", GetString("SI_SKILLTYPE", skillType))
                end
            end
            local hint = (type(abData.GetAcquireHint) == "function") and zo_strformat("<<1>>", abData:GetAcquireHint()) or ""
            if name ~= "" then
                table.insert(grimoires, {
                    id = id,
                    name = name,
                    skillLine = skillLineName,
                    unlocked = unlocked,
                    hint = hint,
                })
            end
        end
    end

    local scriptIds = SCRIBING_DATA_MANAGER:GetAllCraftedAbilityScriptIds() or {}
    for _, sId in ipairs(scriptIds) do
        local sData = SCRIBING_DATA_MANAGER:GetCraftedAbilityScriptData(sId)
        if sData then
            local name = sData:GetFormattedName()
            local slotId = sData:GetScribingSlot()
            local slotName = (slotId > 0) and zo_strformat("<<1>>", GetString("SI_SCRIBINGSLOT", slotId)) or "Script"
            if slotName == "" then slotName = "Script" end
            local unlocked = sData:IsUnlocked() == true
            local desc = (type(sData.GetGeneralDescription) == "function") and zo_strformat("<<1>>", sData:GetGeneralDescription()) or ""
            local hint = (type(sData.GetAcquireHint) == "function") and zo_strformat("<<1>>", sData:GetAcquireHint()) or ""
            if name ~= "" then
                table.insert(scripts, {
                    id = sId,
                    name = name,
                    slotType = slotName,
                    unlocked = unlocked,
                    description = desc,
                    hint = hint,
                })
            end
        end
    end

    self.savedVars.scribing = {
        scannedAt = GetTimeStamp(),
        grimoires = grimoires,
        scripts = scripts,
    }
end

function AC:CatalogLiveActivities()
    if not self.savedVars.activities then self.savedVars.activities = {} end
    local endeavors = { tasks = {}, dailyDone = 0, dailyLimit = 0, weeklyDone = 0, weeklyLimit = 0 }
    local pursuits = { campaigns = {} }
    local dailyLogin = { month = 0, totalDays = 0, claimedCount = 0, claimableDay = 0, rewards = {} }
    local archive = { score = 0, arc = 0, cycle = 0, stage = 0, attemptsRemaining = 0, inArchive = false, archivalFortunes = 0 }

    local limitFn = (type(GetTimedActivityTypeLimitInfo) == "function" and GetTimedActivityTypeLimitInfo)
        or (TIMED_ACTIVITIES_MANAGER and type(TIMED_ACTIVITIES_MANAGER["GetTimedActivityTypeLimitInfo"]) == "function" and function(actType)
            return TIMED_ACTIVITIES_MANAGER:GetTimedActivityTypeLimitInfo(actType)
        end)
        or nil

    if limitFn then
        local dDone, dLim = limitFn(TIMED_ACTIVITY_TYPE_DAILY)
        endeavors.dailyDone = tonumber(dDone) or 0
        endeavors.dailyLimit = tonumber(dLim) or 0

        local wDone, wLim = limitFn(TIMED_ACTIVITY_TYPE_WEEKLY)
        endeavors.weeklyDone = tonumber(wDone) or 0
        endeavors.weeklyLimit = tonumber(wLim) or 0
    end

    if type(GetNumTimedActivities) == "function" then
        local numAct = GetNumTimedActivities()
        for i = 1, numAct do
            local aId = (type(GetTimedActivityId) == "function" and GetTimedActivityId(i)) or i
            local name = (type(GetTimedActivityName) == "function" and zo_strformat("<<1>>", GetTimedActivityName(i))) or ""
            local desc = (type(GetTimedActivityDescription) == "function" and zo_strformat("<<1>>", GetTimedActivityDescription(i))) or ""
            local aType = (type(GetTimedActivityType) == "function" and GetTimedActivityType(i)) or 0
            local typeLabel = (aType == TIMED_ACTIVITY_TYPE_WEEKLY) and "Weekly" or "Daily"
            local prog = (type(GetTimedActivityProgress) == "function" and GetTimedActivityProgress(i)) or 0
            local maxProg = (type(GetTimedActivityMaxProgress) == "function" and GetTimedActivityMaxProgress(i)) or 1
            local remSecs = (type(GetTimedActivityTimeRemainingSeconds) == "function" and GetTimedActivityTimeRemainingSeconds(i)) or 0
            local rewardQty = 0
            if type(GetTimedActivityRewardInfo) == "function" then
                local _, rQty = GetTimedActivityRewardInfo(i, 1)
                rewardQty = tonumber(rQty) or 0
            end
            if name ~= "" then
                table.insert(endeavors.tasks, {
                    id = aId,
                    name = name,
                    description = desc,
                    kind = typeLabel,
                    progress = tonumber(prog) or 0,
                    maxProgress = tonumber(maxProg) or 1,
                    timeRemaining = tonumber(remSecs) or 0,
                    rewardAmount = rewardQty,
                })
            end
        end
    end

    if PROMOTIONAL_EVENT_MANAGER and PROMOTIONAL_EVENT_MANAGER.GetNumActiveCampaigns then
        local nCamp = PROMOTIONAL_EVENT_MANAGER:GetNumActiveCampaigns() or 0
        for ci = 1, nCamp do
            local cData = PROMOTIONAL_EVENT_MANAGER:GetCampaignDataByIndex(ci)
            if cData then
                local cName = (cData.GetDisplayName and zo_strformat("<<1>>", cData:GetDisplayName() or "")) or "Golden Pursuits"
                local secsRem = (cData.GetSecondsRemaining and cData:GetSecondsRemaining()) or 0
                local compActs = (cData.GetNumActivitiesCompleted and cData:GetNumActivitiesCompleted()) or 0
                local numActs = (cData.GetNumActivities and cData:GetNumActivities()) or 0
                local actsList = {}

                local function PushActivity(actObj, idxFallback)
                    if not actObj then return end
                    local aName = (actObj.GetDisplayName and zo_strformat("<<1>>", actObj:GetDisplayName() or "")) or ""
                    local prog = (actObj.GetProgress and actObj:GetProgress()) or 0
                    local thresh = (actObj.GetCompletionThreshold and actObj:GetCompletionThreshold()) or 1
                    local isComp = (actObj.IsComplete and actObj:IsComplete()) == true
                    local claimed = (actObj.IsRewardClaimed and actObj:IsRewardClaimed()) == true
                    local rName = ""
                    local rQty = 1
                    if actObj.GetRewardData then
                        local rData = actObj:GetRewardData()
                        if rData then
                            rName = (rData.GetFormattedName and rData:GetFormattedName()) or (rData.GetName and zo_strformat("<<1>>", rData:GetName() or "")) or ""
                            rQty = (rData.GetQuantity and rData:GetQuantity()) or 1
                        end
                    end
                    if aName ~= "" then
                        table.insert(actsList, {
                            index = idxFallback,
                            name = aName,
                            progress = tonumber(prog) or 0,
                            threshold = tonumber(thresh) or 1,
                            completed = isComp,
                            claimed = claimed,
                            rewardName = rName,
                            rewardQty = tonumber(rQty) or 1,
                        })
                    end
                end

                if numActs > 0 and cData.GetActivityData then
                    for ai = 1, numActs do
                        PushActivity(cData:GetActivityData(ai), ai)
                    end
                elseif cData.ActivitiesIterator then
                    local idx = 0
                    for _, actObj in cData:ActivitiesIterator() do
                        idx = idx + 1
                        PushActivity(actObj, idx)
                    end
                end

                table.insert(pursuits.campaigns, {
                    name = cName,
                    secondsRemaining = tonumber(secsRem) or 0,
                    completedCount = tonumber(compActs) or 0,
                    totalCount = math.max(#actsList, tonumber(numActs) or 0),
                    activities = actsList,
                })
            end
        end
    end

    if type(GetNumRewardsInCurrentDailyLoginMonth) == "function" and type(GetDailyLoginRewardInfoForCurrentMonth) == "function" then
        dailyLogin.month = (type(GetCurrentDailyLoginMonth) == "function" and GetCurrentDailyLoginMonth()) or 0
        dailyLogin.totalDays = GetNumRewardsInCurrentDailyLoginMonth()
        dailyLogin.claimedCount = (type(GetDailyLoginNumRewardsClaimedInMonth) == "function" and GetDailyLoginNumRewardsClaimedInMonth()) or 0
        dailyLogin.claimableDay = (type(GetDailyLoginClaimableRewardIndex) == "function" and GetDailyLoginClaimableRewardIndex()) or 0
        for day = 1, dailyLogin.totalDays do
            local rId, qty, isMilestone = GetDailyLoginRewardInfoForCurrentMonth(day)
            local claimed = type(IsDailyLoginRewardInCurrentMonthClaimed) == "function" and IsDailyLoginRewardInCurrentMonthClaimed(day) == true
            local rName = "Day " .. tostring(day) .. " Reward"
            if rId and REWARDS_MANAGER and type(REWARDS_MANAGER["GetInfoForDailyLoginReward"]) == "function" then
                local info = REWARDS_MANAGER:GetInfoForDailyLoginReward(rId, qty)
                if info then
                    rName = zo_strformat("<<1>>", info.formattedName or info.name or rName)
                end
            end
            table.insert(dailyLogin.rewards, {
                day = day,
                name = rName,
                quantity = tonumber(qty) or 1,
                claimed = claimed,
                isMilestone = isMilestone == true,
            })
        end
    end

    archive.archivalFortunes = GetCurrencyAmount(CURT_ARCHIVAL_FORTUNES, CURRENCY_LOCATION_ACCOUNT)
    archive.inArchive = type(IsInstanceEndlessDungeon) == "function" and IsInstanceEndlessDungeon() == true or false
    archive.score = (type(GetEndlessDungeonScore) == "function" and tonumber(GetEndlessDungeonScore())) or 0
    if type(GetEndlessDungeonCounterValue) == "function" then
        archive.arc = tonumber(GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_ARC)) or 0
        archive.cycle = tonumber(GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_CYCLE)) or 0
        archive.stage = tonumber(GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_STAGE)) or 0
        archive.attemptsRemaining = tonumber(GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_WIPES_REMAINING)) or 0
    end

    self.savedVars.activities = {
        scannedAt = GetTimeStamp(),
        endeavors = endeavors,
        goldenPursuits = pursuits,
        dailyLogin = dailyLogin,
        infiniteArchive = archive,
    }
end

function AC:CatalogMailbox()
    if not self.savedVars.mailbox then self.savedVars.mailbox = {} end

    local charId = GetCurrentCharacterId()
    local charName = zo_strformat("<<1>>", GetUnitName("player"))
    local items = {}

    local mailId = GetNextMailId(nil)
    while mailId ~= nil do
        local senderDisplay, senderChar, subject, _, unread, fromSystem, fromCS, returned, numAttach, attachedGold, codAmount, expiresInDays = GetMailItemInfo(mailId)
        local senderText = (senderDisplay and senderDisplay ~= "") and senderDisplay or (senderChar or "")
        if fromSystem then senderText = (senderText ~= "" and senderText) or "System Mail" end
        if fromCS then senderText = "Customer Support" end
        table.insert(items, {
            mailId = zo_getSafeId64Key(mailId),
            sender = zo_strformat("<<1>>", senderText),
            subject = zo_strformat("<<1>>", subject or "(No Subject)"),
            unread = unread == true,
            fromSystem = (fromSystem == true) or (fromCS == true),
            returned = returned == true,
            numAttachments = tonumber(numAttach) or 0,
            attachedGold = tonumber(attachedGold) or 0,
            codAmount = tonumber(codAmount) or 0,
            expiresInDays = tonumber(expiresInDays) or 0,
        })
        mailId = GetNextMailId(mailId)
    end

    self.savedVars.mailbox[charId] = {
        charId = charId,
        charName = charName,
        lastUpdated = GetTimeStamp(),
        items = items,
    }
end

--------------------------------------------------------------------------------
-- 8. Master Scan & Event Registration
--------------------------------------------------------------------------------
function AC:FlushLiveInventorySync(forceAll)
    EVENT_MANAGER:UnregisterForUpdate(SYNC_TIMER_NAME)

    local syncChar = pendingSyncFlags.char or forceAll
    local syncBank = pendingSyncFlags.bank or forceAll
    local syncHouseBag = pendingSyncFlags.houseBag or (HOUSE_CHEST_BAGS[activeBankingBag] and activeBankingBag or nil)

    pendingSyncFlags.char = false
    pendingSyncFlags.bank = false
    pendingSyncFlags.houseBag = nil

    if not syncChar and not syncBank and not syncHouseBag then
        return
    end

    if syncChar then
        self:RefreshCharacterInventory()
    end
    if syncBank then
        self:CatalogBankAndCurrencies()
    end
    if syncHouseBag and HOUSE_CHEST_BAGS[syncHouseBag] then
        self:CatalogHouseChest(syncHouseBag, true)
    end

    self:CatalogFurnishings()
    self.savedVars.lastUpdated = GetTimeStamp()
end

function AC:ScheduleLiveInventorySync(opts)
    if opts then
        if opts.char then pendingSyncFlags.char = true end
        if opts.bank then pendingSyncFlags.bank = true end
        if opts.houseBag and HOUSE_CHEST_BAGS[opts.houseBag] then
            pendingSyncFlags.houseBag = opts.houseBag
        end
    end

    EVENT_MANAGER:UnregisterForUpdate(SYNC_TIMER_NAME)
    EVENT_MANAGER:RegisterForUpdate(SYNC_TIMER_NAME, pendingSyncFlags.houseBag and 50 or 100, function()
        AC:FlushLiveInventorySync(false)
    end)
end

function AC:ScheduleGuildBankSync()
    EVENT_MANAGER:UnregisterForUpdate(GB_TIMER_NAME)
    EVENT_MANAGER:RegisterForUpdate(GB_TIMER_NAME, 300, function()
        EVENT_MANAGER:UnregisterForUpdate(GB_TIMER_NAME)
        AC:CatalogGuildBank()
        AC:RefreshCharacterInventory()
        AC:CatalogFurnishings()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
end

function AC:ScheduleTradingHouseSync(allowEmpty)
    EVENT_MANAGER:UnregisterForUpdate(TH_TIMER_NAME)
    EVENT_MANAGER:RegisterForUpdate(TH_TIMER_NAME, 350, function()
        EVENT_MANAGER:UnregisterForUpdate(TH_TIMER_NAME)
        AC:ScanActiveTradingHouseListings(allowEmpty)
    end)
end

function AC:SchedulePlacedFurnishingsSync()
    EVENT_MANAGER:UnregisterForUpdate(PLACED_TIMER_NAME)
    EVENT_MANAGER:RegisterForUpdate(PLACED_TIMER_NAME, 500, function()
        EVENT_MANAGER:UnregisterForUpdate(PLACED_TIMER_NAME)
        AC:CatalogPlacedFurnishings()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
end

function AC:RunFullScan(isManual)
    EVENT_MANAGER:UnregisterForUpdate(SYNC_TIMER_NAME)
    EVENT_MANAGER:UnregisterForUpdate(GB_TIMER_NAME)
    EVENT_MANAGER:UnregisterForUpdate(TH_TIMER_NAME)
    EVENT_MANAGER:UnregisterForUpdate(PLACED_TIMER_NAME)
    pendingSyncFlags.char = false
    pendingSyncFlags.bank = false
    pendingSyncFlags.houseBag = nil

    self:CatalogCharacter()
    self:CatalogBankAndCurrencies()
    self:CatalogGuildKiosks()
    self:CatalogAntiquityLeads()
    self:CatalogAntiquitiesCodex()
    self:CatalogSetCollections()
    self:CatalogCollectibles()
    self:CatalogAchievements()
    self:CatalogTitles()
    self:CatalogTribute()
    self:CatalogSeasonTomes()
    self:CatalogScribing()
    self:CatalogLiveActivities()
    self:CatalogFurnishings()
    self:CatalogPlacedFurnishings()
    if GetNumMailItems and GetNumMailItems() and GetNumMailItems() > 0 then
        self:CatalogMailbox()
    end
    if GetSelectedGuildBankId and GetSelectedGuildBankId() and GetSelectedGuildBankId() > 0 then
        self:CatalogGuildBank()
    end
    self.savedVars.lastUpdated = GetTimeStamp()
    initialScanComplete = true

    if isManual then
        d("[Elder Almanac] Manual full scan complete!")
    else
        d("[Elder Almanac] Session login scan complete.")
    end
end

local function OnAddOnLoaded(event, addonName)
    if addonName ~= AC.name then return end
    EVENT_MANAGER:UnregisterForEvent(AC.name, EVENT_ADD_ON_LOADED)

    AC.savedVars = ZO_SavedVars:NewAccountWide("AccountCatalogerVars", AC.version, nil, defaults, GetWorldName())

    -- Manual force-rescan slash command
    SLASH_COMMANDS["/catalog"] = function()
        AC:RunFullScan(true)
    end

    -- Session-throttled login scan; also scan placed furnishings whenever zoning into an owned house
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_PLAYER_ACTIVATED, function()
        if not hasScannedThisSession then
            hasScannedThisSession = true
            zo_callLater(function() AC:RunFullScan(false) end, 2500)
        elseif GetCurrentZoneHouseId() > 0 then
            zo_callLater(function() AC:SchedulePlacedFurnishingsSync() end, 1500)
        end
    end)

    -- Flush latest bags, bank, currencies, and open chest before /reloadui, zone transition, or logout
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_PLAYER_DEACTIVATED, function()
        if initialScanComplete then
            AC:FlushLiveInventorySync(true)
        end
    end)

    -- Banks and Housing Storage Chests (open AND close snapshots)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_OPEN_BANK, function(_, bankingBag)
        activeBankingBag = bankingBag
        if HOUSE_CHEST_BAGS[bankingBag] then
            AC:CatalogHouseChest(bankingBag, false)
        else
            AC:CatalogBankAndCurrencies()
        end
        AC:CatalogFurnishings()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_CLOSE_BANK, function()
        if initialScanComplete or activeBankingBag ~= nil then
            AC:FlushLiveInventorySync(true)
        end
        activeBankingBag = nil
    end)

    -- Live debounced sync whenever items move between Backpack, Worn, Bank, ESO+ Bank, Craft Bag, or House Chests
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bagId)
        if not initialScanComplete then return end

        if bagId == BAG_BACKPACK or bagId == BAG_WORN then
            local opts = { char = true }
            if activeBankingBag == BAG_BANK or activeBankingBag == BAG_SUBSCRIBER_BANK then
                opts.bank = true
            elseif HOUSE_CHEST_BAGS[activeBankingBag] then
                opts.houseBag = activeBankingBag
            end
            AC:ScheduleLiveInventorySync(opts)
        elseif bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK or bagId == BAG_VIRTUAL then
            AC:ScheduleLiveInventorySync({ bank = true, char = true })
        elseif HOUSE_CHEST_BAGS[bagId] then
            AC:ScheduleLiveInventorySync({ houseBag = bagId, char = true })
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(AC.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)

    -- Live currency updates (gold banked/withdrawn, AP, Tel Var, vouchers, transmutes, etc.)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_CURRENCY_UPDATE, function()
        if not initialScanComplete then return end
        AC:ScheduleLiveInventorySync({ char = true, bank = true })
    end)

    -- Guild Banks (also rescan character backpack & furnishings on item deposit/withdrawal)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_GUILD_BANK_ITEMS_READY, function()
        AC:CatalogGuildBank()
        AC:CatalogFurnishings()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_OPEN_GUILD_BANK, function()
        zo_callLater(function() AC:CatalogGuildBank() end, 500)
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_GUILD_BANK_SELECTED, function()
        zo_callLater(function() AC:CatalogGuildBank() end, 500)
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_GUILD_BANK_ITEM_ADDED, function()
        AC:ScheduleGuildBankSync()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_GUILD_BANK_ITEM_REMOVED, function()
        AC:ScheduleGuildBankSync()
    end)

    -- Trading House (Guild Store active listings & kiosk tracking)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_OPEN_TRADING_HOUSE, function()
        AC:CatalogGuildKiosks()
        AC:ScheduleTradingHouseSync(false)
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_TRADING_HOUSE_STATUS_RECEIVED, function()
        RequestTradingHouseListings()
        AC:ScheduleTradingHouseSync(false)
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, function(_, _, result)
        if not TRADING_HOUSE_RESULT_SUCCESS or result == TRADING_HOUSE_RESULT_SUCCESS then
            AC:ScheduleTradingHouseSync(true)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_CLOSE_TRADING_HOUSE, function()
        AC:ScanActiveTradingHouseListings(false)
    end)

    -- Live updates: Motifs & Recipes
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_STYLE_LEARNED, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].motifs = ScanMotifs()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_RECIPE_LEARNED, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].recipes = ScanRecipes()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    -- Live updates: Antiquities Leads & Codex
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ANTIQUITY_LEAD_ACQUIRED, function()
        AC:CatalogAntiquityLeads()
        AC:CatalogAntiquitiesCodex()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ANTIQUITY_DIGGING_EXIT, function()
        AC:CatalogAntiquityLeads()
        AC:CatalogAntiquitiesCodex()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    -- Live updates: Item Set Collections & Lorebooks
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ITEM_SET_COLLECTION_UPDATED, function()
        AC:CatalogSetCollections()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_LORE_BOOK_LEARNED, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].lorebooks = ScanLorebooks()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    -- Live updates: Collectibles (mounts, pets, houses, costumes, etc.)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_COLLECTION_UPDATED, function()
        AC:CatalogCollectibles()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_HOUSING_PRIMARY_RESIDENCE_SET, function()
        AC:CatalogCollectibles()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_HOUSING_FURNITURE_PLACED, function()
        AC:SchedulePlacedFurnishingsSync()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_HOUSING_FURNITURE_REMOVED, function()
        AC:SchedulePlacedFurnishingsSync()
    end)

    -- Live updates: Achievements
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ACHIEVEMENT_AWARDED, function()
        AC:CatalogAchievements()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    -- Live updates: Trait Research and mount training
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_SMITHING_TRAIT_RESEARCH_STARTED, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].craftingTraits = ScanCraftingTraits()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_RIDING_SKILL_IMPROVEMENT, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].riding = ScanRidingSkills()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    -- Live updates: Champion Points & Action Bars
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_CHAMPION_PURCHASE_RESULT, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].cpSetup = ScanChampionPoints()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].build = ScanBuildAndSets()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)

    -- Live updates: Companions, Mail, Scribing, Endeavors, Golden Pursuits, Daily Login, Armory
    local function RefreshCharacterCompanion()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            local comp = ScanActiveCompanion()
            AC.savedVars.characters[charId].companion = comp
            if comp and comp.rapport then
                AC.savedVars.characters[charId].companionRapport = comp.rapport
            end
            AC.savedVars.characters[charId].companions = UpdateCompanionRecordMap(AC.savedVars.characters[charId].companions)
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_COMPANION_ACTIVATED, RefreshCharacterCompanion)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_COMPANION_RAPPORT_UPDATE, RefreshCharacterCompanion)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_COMPANION_EXPERIENCE_GAIN, RefreshCharacterCompanion)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_MAIL_INBOX_UPDATE, function()
        AC:CatalogMailbox()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED, function()
        AC:CatalogLiveActivities()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_PROMOTIONAL_EVENTS_ACTIVITY_TRACKING_UPDATED, function()
        AC:CatalogLiveActivities()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_DAILY_LOGIN_REWARDS_CLAIMED, function()
        AC:CatalogLiveActivities()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_CRAFTED_ABILITY_LOCK_STATE_CHANGED, function()
        AC:CatalogScribing()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_CRAFTED_ABILITY_SCRIPT_LOCK_STATE_CHANGED, function()
        AC:CatalogScribing()
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, function()
        local charId = GetCurrentCharacterId()
        if AC.savedVars.characters[charId] then
            AC.savedVars.characters[charId].armoryBuilds = ScanArmoryBuilds()
            AC.savedVars.characters[charId].build = ScanBuildAndSets()
            AC.savedVars.characters[charId].lastSeen = GetTimeStamp()
        end
        AC.savedVars.lastUpdated = GetTimeStamp()
    end)
end

EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
