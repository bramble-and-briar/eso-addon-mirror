local Research = {
    queue = {},
    isResearching = false,
    keybindStripDescriptor =
    {
        {
            name = "Research",
            keybind = "LEOTRAINER_RESEARCH",
            callback = function() LeoTrainer.research.ResearchNext() end,
        },
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
    }
}

local lineList
local addedLines = {}

local function resolveTraitIndex(craftSkill, line, itemTraitType)
    if not craftSkill or not line or not itemTraitType then return nil end
    local _, _, numTraits = GetSmithingResearchLineInfo(craftSkill, line)
    for traitIndex = 1, numTraits do
        if GetSmithingResearchLineTraitInfo(craftSkill, line, traitIndex) == itemTraitType then
            return traitIndex
        end
    end
    return nil
end

function Research.GetResearchData(link)
    if not link then return false end

    local craftSkill, line
    local traitType = GetItemLinkTraitInfo(link)
    local equipType = GetItemLinkEquipType(link)

    if traitType == ITEM_TRAIT_TYPE_NONE
        or traitType == ITEM_TRAIT_TYPE_ARMOR_INTRICATE or traitType == ITEM_TRAIT_TYPE_ARMOR_ORNATE
        or traitType == ITEM_TRAIT_TYPE_WEAPON_INTRICATE or traitType == ITEM_TRAIT_TYPE_WEAPON_ORNATE
        or traitType == ITEM_TRAIT_TYPE_JEWELRY_INTRICATE or traitType == ITEM_TRAIT_TYPE_JEWELRY_ORNATE then
        return false
    end

    local armorType = GetItemLinkArmorType(link)
    local weaponType = GetItemLinkWeaponType(link)

    if weaponType == WEAPONTYPE_AXE then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 1
    elseif weaponType == WEAPONTYPE_HAMMER then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 2
    elseif weaponType == WEAPONTYPE_SWORD then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 3
    elseif weaponType == WEAPONTYPE_TWO_HANDED_AXE then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 4
    elseif weaponType == WEAPONTYPE_TWO_HANDED_HAMMER then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 5
    elseif weaponType == WEAPONTYPE_TWO_HANDED_SWORD then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 6
    elseif weaponType == WEAPONTYPE_DAGGER then craftSkill = CRAFTING_TYPE_BLACKSMITHING; line = 7
    elseif weaponType == WEAPONTYPE_BOW then craftSkill = CRAFTING_TYPE_WOODWORKING; line = 1
    elseif weaponType == WEAPONTYPE_FIRE_STAFF then craftSkill = CRAFTING_TYPE_WOODWORKING; line = 2
    elseif weaponType == WEAPONTYPE_FROST_STAFF then craftSkill = CRAFTING_TYPE_WOODWORKING; line = 3
    elseif weaponType == WEAPONTYPE_LIGHTNING_STAFF then craftSkill = CRAFTING_TYPE_WOODWORKING; line = 4
    elseif weaponType == WEAPONTYPE_HEALING_STAFF then craftSkill = CRAFTING_TYPE_WOODWORKING; line = 5
    elseif weaponType == WEAPONTYPE_SHIELD then craftSkill = CRAFTING_TYPE_WOODWORKING; line = 6
    elseif equipType == EQUIP_TYPE_NECK then craftSkill = CRAFTING_TYPE_JEWELRYCRAFTING; line = 1
    elseif equipType == EQUIP_TYPE_RING then craftSkill = CRAFTING_TYPE_JEWELRYCRAFTING; line = 2
    else
        local armorLine
        if equipType == EQUIP_TYPE_CHEST then armorLine = 1
        elseif equipType == EQUIP_TYPE_FEET then armorLine = 2
        elseif equipType == EQUIP_TYPE_HAND then armorLine = 3
        elseif equipType == EQUIP_TYPE_HEAD then armorLine = 4
        elseif equipType == EQUIP_TYPE_LEGS then armorLine = 5
        elseif equipType == EQUIP_TYPE_SHOULDERS then armorLine = 6
        elseif equipType == EQUIP_TYPE_WAIST then armorLine = 7
        end

        if armorLine then
            if armorType == ARMORTYPE_HEAVY then
                craftSkill = CRAFTING_TYPE_BLACKSMITHING
                line = armorLine + 7
            elseif armorType == ARMORTYPE_MEDIUM then
                craftSkill = CRAFTING_TYPE_CLOTHIER
                line = armorLine + 7
            elseif armorType == ARMORTYPE_LIGHT then
                craftSkill = CRAFTING_TYPE_CLOTHIER
                line = armorLine
            end
        end
    end

    local trait = resolveTraitIndex(craftSkill, line, traitType)
    if craftSkill and line and trait then
        return craftSkill, line, trait
    end
    return false
end

local function canIResearchItem(itemLink)
    local craftSkill, line, trait = Research.GetResearchData(itemLink)
    if not craftSkill then return false end

    if not CanItemLinkBeTraitResearched(itemLink) then
        return false
    end

    local _, isResearching = LeoAltholic.ResearchStatus(craftSkill, line, trait)
    if isResearching then
        return false
    end

    return true
end

function Research.CanItemBeResearched(bagId, slotIndex, itemLink, craftSkill)
    if IsItemPlayerLocked(bagId, slotIndex) then return false end

    if itemLink == nil then itemLink = GetItemLink(bagId, slotIndex) end

    local itemType = GetItemType(bagId, slotIndex)
    if itemType ~= ITEMTYPE_ARMOR and itemType ~= ITEMTYPE_WEAPON and itemType ~= ITEMTYPE_TRINKET then return false end

    local uid = LeoTrainer.GetItemUniqueIdString and LeoTrainer.GetItemUniqueIdString(bagId, slotIndex)
    if uid and LeoTrainer.data and LeoTrainer.data.reservations and LeoTrainer.data.reservations[uid] then
        return true
    end

    if not FCOIS then return false end

    if FCOIS.IsIconEnabled(FCOIS_CON_ICON_RESEARCH) and not FCOIS.IsMarked(bagId, slotIndex, FCOIS_CON_ICON_RESEARCH) then
        return false
    end

    local creator = GetItemCreatorName(bagId, slotIndex)
    if not LeoTrainer.settings.research.allowCrafted and creator ~= nil and creator ~= "" then
        return false
    end

    local hasSet = GetItemLinkSetInfo(itemLink)
    if not LeoTrainer.settings.research.allowSets and hasSet then
        return false
    end

    if craftSkill ~= nil and craftSkill > 0 and LeoTrainer.settings.research.maxQuality[craftSkill] < GetItemFunctionalQuality(bagId, slotIndex) then
        return false
    end

    return true
end

function Research.ScanBags()
    local list = {}
    local bags = { BAG_BACKPACK, BAG_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bags, BAG_SUBSCRIBER_BANK)
    end
    for _, bagId in ipairs(bags) do
        for slotIndex = 0, GetBagSize(bagId) - 1 do
            if GetItemId(bagId, slotIndex) ~= 0
                and not IsItemPlayerLocked(bagId, slotIndex)
                and not (FCOIS and FCOIS.IsMarked(bagId, slotIndex, FCOIS_CON_ICON_LOCK)) then
                local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
                local craftSkill, line, trait = LeoTrainer.research.GetResearchData(itemLink)
                if craftSkill and LeoTrainer.research.CanItemBeResearched(bagId, slotIndex, itemLink, craftSkill) then
                    table.insert(list, {
                        bagId = bagId,
                        slotIndex = slotIndex,
                        itemLink = itemLink,
                        craftSkill = craftSkill,
                        line = line,
                        trait = trait,
                        selected = false
                    })
                end
            end
        end
    end

    return list
end

function Research.ScanBagsUnfiltered()
    local list = {}
    local bags = { BAG_BACKPACK, BAG_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bags, BAG_SUBSCRIBER_BANK)
    end
    for _, bagId in ipairs(bags) do
        for slotIndex = 0, GetBagSize(bagId) - 1 do
            if GetItemId(bagId, slotIndex) ~= 0
                and not IsItemPlayerLocked(bagId, slotIndex)
                and not (FCOIS and FCOIS.IsMarked(bagId, slotIndex, FCOIS_CON_ICON_LOCK)) then
                local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
                local craftSkill, line, trait = LeoTrainer.research.GetResearchData(itemLink)
                if craftSkill then
                    local hasSet = GetItemLinkSetInfo(itemLink)
                    if LeoTrainer.settings.research.allowSets or not hasSet then
                        table.insert(list, {
                            bagId = bagId,
                            slotIndex = slotIndex,
                            itemLink = itemLink,
                            craftSkill = craftSkill,
                            line = line,
                            trait = trait,
                            selected = false
                        })
                    end
                end
            end
        end
    end

    return list
end

function Research.HandleItem(bagId, slotIndex, itemLink, craftSkill, suppressLog)
    local itemCraftSkill, line, trait = Research.GetResearchData(itemLink)

    if itemCraftSkill ~= craftSkill then return false end

    if not Research.CanItemBeResearched(bagId, slotIndex, itemLink, craftSkill) then return false end

    if not canIResearchItem(itemLink) then return false end

    if LeoTrainer.settings.research.listInChat and not suppressLog then
        LeoTrainer.log("Can be researched: " .. itemLink)
    end

    table.insert(Research.queue, {
        bagId = bagId,
        slotIndex = slotIndex,
        itemLink = itemLink,
        craftSkill = craftSkill,
        line = line,
        trait = trait,
        uid = LeoTrainer.GetItemUniqueIdString and LeoTrainer.GetItemUniqueIdString(bagId, slotIndex),
        selected = false,
        isResearching = false
    })

    return true
end

local function isLineBlocked(craftSkill, charLines, line)
    if addedLines[line] then return true end
    if charLines then
        for _, lineData in ipairs(charLines) do
            if lineData.line == line and (lineData.added or lineData.isResearching) then
                return true
            end
        end
    end
    local _, _, numTraits = GetSmithingResearchLineInfo(craftSkill, line)
    for traitIndex = 1, (numTraits or 0) do
        if GetSmithingResearchLineTraitTimes(craftSkill, line, traitIndex) ~= nil then
            return true
        end
    end
    return false
end

local function isQueuedItemStillValid(data)
    if not data or GetItemId(data.bagId, data.slotIndex) == 0 or IsItemPlayerLocked(data.bagId, data.slotIndex) then
        return false
    end
    if data.uid and LeoTrainer.GetItemUniqueIdString then
        return LeoTrainer.GetItemUniqueIdString(data.bagId, data.slotIndex) == data.uid
    end
    return true
end

function Research.OnResearchComplete(_, craftSkill)
    EVENT_MANAGER:UnregisterForUpdate(LeoTrainer.name .. ".ResearchTimeout")
    EVENT_MANAGER:UnregisterForEvent(LeoTrainer.name, EVENT_CRAFT_COMPLETED)

    if not Research.isResearching then
        if GetCraftingInteractionType() == craftSkill then
            LeoTrainer.nextStage(true)
        end
        return
    end

    for j, data in pairs(Research.queue) do
        if data.isResearching == true then
            if data.uid and LeoTrainer.data and LeoTrainer.data.reservations then
                LeoTrainer.data.reservations[data.uid] = nil
            end
            table.remove(Research.queue, j)
            break
        end
    end
    Research.isResearching = false

    if GetCraftingInteractionType() ~= craftSkill then
        return
    end

    local researching, total = LeoAltholic.GetResearchCounters(craftSkill)
    if researching >= total then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(Research.keybindStripDescriptor)
        LeoTrainer.debug("No empty research slots.")
        LeoTrainer.nextStage(true)
        return
    end

    if #Research.queue > 0 then
        zo_callLater(function()
            if GetCraftingInteractionType() ~= craftSkill then return end
            Research.ResearchNext(craftSkill)
        end, 200)
        return
    end

    KEYBIND_STRIP:RemoveKeybindButtonGroup(Research.keybindStripDescriptor)
    LeoTrainer.nextStage(true)
end

local function OnResearchTimeout(craftSkill)
    return function()
        EVENT_MANAGER:UnregisterForUpdate(LeoTrainer.name .. ".ResearchTimeout")
        EVENT_MANAGER:UnregisterForEvent(LeoTrainer.name, EVENT_CRAFT_COMPLETED)
        Research.isResearching = false
        for _, data in pairs(Research.queue) do
            data.isResearching = false
        end
        if GetCraftingInteractionType() ~= craftSkill then
            return
        end
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "Timeout during research")
        LeoTrainer.nextStage()
    end
end

local function startResearchItem(craftSkill, charLines, lineIdx, queueIdx, data)
    addedLines[data.line] = true
    if charLines and lineIdx and charLines[lineIdx] then
        charLines[lineIdx].added = true
    end
    local itemLink = GetItemLink(data.bagId, data.slotIndex, LINK_STYLE_BRACKETS)
    local traitType = GetItemLinkTraitInfo(itemLink)
    local traitName = GetString("SI_ITEMTRAITTYPE", traitType)
    local message = zo_strformat("<<1>> <<2>> (<<3>>)",
        GetString(SI_GAMEPAD_SMITHING_CURRENT_RESEARCH_HEADER),
        itemLink,
        traitName)
    LeoTrainer.log(message)

    EVENT_MANAGER:RegisterForUpdate(LeoTrainer.name .. ".ResearchTimeout", 2000, OnResearchTimeout(craftSkill))
    EVENT_MANAGER:RegisterForEvent(LeoTrainer.name, EVENT_CRAFT_COMPLETED, Research.OnResearchComplete)

    Research.isResearching = true
    Research.queue[queueIdx].isResearching = true
    ResearchSmithingTrait(data.bagId, data.slotIndex)
end

function Research.ResearchNext(craftSkill)
    if Research.isResearching then return end

    if craftSkill == nil then craftSkill = GetCraftingInteractionType() end

    if craftSkill <= 0 or GetCraftingInteractionType() ~= craftSkill or not LeoTrainer.IsInUsableStation() then
        LeoTrainer.debug("Nothing to research here.")
        return
    end

    if #Research.queue == 0 then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(Research.keybindStripDescriptor)
        LeoTrainer.debug("Nothing on research queue")
        LeoTrainer.nextStage()
        return
    end

    if not LeoAltholic.HasStillResearchFor(craftSkill) then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(Research.keybindStripDescriptor)
        LeoTrainer.debug("Nothing to research here.")
        LeoTrainer.nextStage()
        return
    end

    local myId = LeoTrainer.GetCurrentCharacterKey()
    local researching, total = LeoAltholic.GetResearchCounters(craftSkill)
    if researching >= total then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(Research.keybindStripDescriptor)
        LeoTrainer.debug("No empty research slots.")
        LeoTrainer.nextStage()
        return
    end

    if IsPerformingCraftProcess() == true
        or (ZO_CraftingUtils_IsPerformingCraftProcess and ZO_CraftingUtils_IsPerformingCraftProcess()) then
        LeoTrainer.debug("Still crafting")
        zo_callLater(function()
            if GetCraftingInteractionType() ~= craftSkill then return end
            Research.ResearchNext(craftSkill)
        end, 500)
        return
    end

    if lineList == nil then lineList = LeoTrainer.GetPriorityLineList(myId, craftSkill) end
    local charLines = lineList and myId and lineList[myId] and lineList[myId][craftSkill]
    local reservations = LeoTrainer.data and LeoTrainer.data.reservations or {}

    if charLines and #charLines > 0 then
        -- Pass 1: Items explicitly reserved for this character
        for i, lineData in ipairs(charLines) do
            if not isLineBlocked(craftSkill, charLines, lineData.line) then
                for j, data in pairs(Research.queue) do
                    local res = data.uid and reservations[data.uid]
                    if lineData.line == data.line and isQueuedItemStillValid(data)
                        and res and LeoTrainer.IsSameCharacter(res.trainee, myId) then
                        startResearchItem(craftSkill, charLines, i, j, data)
                        return
                    end
                end
            end
        end

        -- Pass 2: Unreserved items (or items reserved for "Anyone"), never poaching another alt's reservation
        for i, lineData in ipairs(charLines) do
            if not isLineBlocked(craftSkill, charLines, lineData.line) then
                for j, data in pairs(Research.queue) do
                    local res = data.uid and reservations[data.uid]
                    local reservedForOther = res and res.trainee and res.trainee ~= "Anyone" and not LeoTrainer.IsSameCharacter(res.trainee, myId)
                    if lineData.line == data.line and isQueuedItemStillValid(data) and not reservedForOther then
                        startResearchItem(craftSkill, charLines, i, j, data)
                        return
                    end
                end
            end
        end
    end

    -- Fallback: If charLines was empty or had no matching line, check queued items for this craftSkill
    for j, data in pairs(Research.queue) do
        if data.craftSkill == craftSkill
            and not data.isResearching
            and not isLineBlocked(craftSkill, charLines, data.line)
            and isQueuedItemStillValid(data)
            and CanItemLinkBeTraitResearched(data.itemLink) then
            local res = data.uid and reservations[data.uid]
            local reservedForOther = res and res.trainee and res.trainee ~= "Anyone" and not LeoTrainer.IsSameCharacter(res.trainee, myId)
            if not reservedForOther then
                local matchedIdx = nil
                if charLines then
                    for i, lineData in ipairs(charLines) do
                        if lineData.line == data.line then
                            matchedIdx = i
                            break
                        end
                    end
                end
                startResearchItem(craftSkill, charLines, matchedIdx, j, data)
                return
            end
        end
    end

    LeoTrainer.debug("No item found for research")
    LeoTrainer.nextStage()
end

function Research.ShouldResearch(craftSkill)
    return LeoAltholic.HasStillResearchFor(craftSkill)
end

function Research.HasAutoWork(craftSkill)
    if craftSkill == CRAFTING_TYPE_ENCHANTING or not LeoAltholic.HasStillResearchFor(craftSkill) then
        return false
    end
    local researching, total = LeoAltholic.GetResearchCounters(craftSkill)
    return #Research.queue > 0 and researching < total
end

function Research.UpdateKeybind(craftSkill)
    if craftSkill == CRAFTING_TYPE_ENCHANTING or not LeoAltholic.HasStillResearchFor(craftSkill) then
        return
    end
    local researching, total = LeoAltholic.GetResearchCounters(craftSkill)
    if #Research.queue > 0 and researching < total then
        KEYBIND_STRIP:AddKeybindButtonGroup(Research.keybindStripDescriptor)
    end
end

function Research.OnStationEnter(craftSkill)
    lineList = nil
    addedLines = {}
    if craftSkill == CRAFTING_TYPE_ENCHANTING or not LeoAltholic.HasStillResearchFor(craftSkill) then
        LeoTrainer.nextStage()
        return
    end

    Research.UpdateKeybind(craftSkill)

    local researching, total = LeoAltholic.GetResearchCounters(craftSkill)
    if #Research.queue == 0 or not LeoTrainer.settings.research.auto or researching >= total then
        LeoTrainer.nextStage()
        return
    end

    Research.ResearchNext(craftSkill)
end

function Research.OnStationExit(craftSkill)
    EVENT_MANAGER:UnregisterForUpdate(LeoTrainer.name .. ".ResearchTimeout")
    EVENT_MANAGER:UnregisterForEvent(LeoTrainer.name, EVENT_CRAFT_COMPLETED)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(Research.keybindStripDescriptor)
    Research.isResearching = false
    lineList = nil
    addedLines = {}
    Research.queue = {}
end

function Research.Initialize()
    local charList = LeoAltholic.ExportCharacters()

    LeoTrainer.knowledge = {}
    LeoTrainer.missingKnowledge = {}

    for _, char in pairs(charList) do
        local charKey = LeoTrainer.GetCharacterId(char)
        if charKey then
            if LeoTrainer.data.trackedTraits[charKey] == nil then
                LeoTrainer.data.trackedTraits[charKey] = {}
            end
            if not LeoTrainer.data.fillSlot[charKey] then
                LeoTrainer.data.fillSlot[charKey] = {}
            end
            for _, craftId in pairs(LeoAltholic.craftResearch) do
                LeoTrainer.data.trackedTraits[charKey][craftId] = LeoTrainer.data.trackedTraits[charKey][craftId] or false
                LeoTrainer.data.fillSlot[charKey][craftId] = LeoTrainer.data.fillSlot[charKey][craftId] or false
            end

            for _, craft in pairs(LeoAltholic.craftResearch) do
                if LeoTrainer.knowledge[craft] == nil then LeoTrainer.knowledge[craft] = {} end
                if LeoTrainer.missingKnowledge[craft] == nil then LeoTrainer.missingKnowledge[craft] = {} end
                for line = 1, GetNumSmithingResearchLines(craft) do
                    if LeoTrainer.knowledge[craft][line] == nil then LeoTrainer.knowledge[craft][line] = {} end
                    if LeoTrainer.missingKnowledge[craft][line] == nil then LeoTrainer.missingKnowledge[craft][line] = {} end
                    local _, _, numTraits = GetSmithingResearchLineInfo(craft, line)
                    for trait = 1, numTraits do
                        if LeoTrainer.knowledge[craft][line][trait] == nil then LeoTrainer.knowledge[craft][line][trait] = {} end
                        if LeoTrainer.missingKnowledge[craft][line][trait] == nil then LeoTrainer.missingKnowledge[craft][line][trait] = {} end
                        if LeoTrainer.IsTraitKnownOrFinished(char, craft, line, trait) then
                            table.insert(LeoTrainer.knowledge[craft][line][trait], charKey)
                        else
                            table.insert(LeoTrainer.missingKnowledge[craft][line][trait], charKey)
                        end
                    end
                end
            end
        end
    end
end

LeoTrainer.research = Research