local Craft = {
    namesToPatternIndexes = {},
    isCrafting = false
}

function Craft.Initialize()
end

function Craft.MaxStyle(piece, usedStyles)
    local maxStyleId = -1
    local maxQty = 0
    for _, i in ipairs(LeoTrainer.const.racialStyles) do
        if IsSmithingStyleKnown(i, piece) == true then
            local qty = GetCurrentSmithingStyleItemCount(i) - (usedStyles and usedStyles[i] or 0)
            if qty > maxQty then
                maxStyleId = i
                maxQty = qty
            end
        end
    end
    return maxStyleId
end

function Craft.GetPatternIndexes(craft)
    Craft.namesToPatternIndexes[craft] = {
        ["names"] = {},
        ["lines"] = {}
    }
    for patternIndex = 1, GetNumSmithingPatterns() do
        local _, name = GetSmithingPatternInfo(patternIndex)
        Craft.namesToPatternIndexes[craft]["names"][name] = patternIndex
    end

    for line = 1, GetNumSmithingResearchLines(craft) do
        local lineName = GetSmithingResearchLineInfo(craft, line)
        Craft.namesToPatternIndexes[craft]["lines"][line] = Craft.namesToPatternIndexes[craft]["names"][lineName]
    end
end

function Craft.GetPattern(craftSkill, line)
    return Craft.namesToPatternIndexes[craftSkill] and Craft.namesToPatternIndexes[craftSkill]["lines"][line] or nil
end

local function wasCraftedByMe(bagId, slotIndex)
    local creator = GetItemCreatorName(bagId, slotIndex)
    if creator == nil or creator == "" then return false end

    local charList = LeoAltholic.ExportCharacters and LeoAltholic.ExportCharacters()
    if charList then
        for _, char in pairs(charList) do
            if char and char.bio and creator == char.bio.name then
                return true
            end
        end
    end

    return false
end

function Craft.ScanBackpackForCrafted()
    local list = {}
    local bag = SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)
    for _, data in pairs(bag) do
        local itemLink = GetItemLink(data.bagId, data.slotIndex, LINK_STYLE_BRACKETS)
        local itemType = GetItemType(data.bagId, data.slotIndex)
        local trait = GetItemLinkTraitInfo(itemLink)
        if wasCraftedByMe(data.bagId, data.slotIndex)
            and (itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON)
            and trait ~= ITEM_TRAIT_TYPE_NONE
            and GetItemFunctionalQuality(data.bagId, data.slotIndex) == ITEM_FUNCTIONAL_QUALITY_NORMAL then
            table.insert(list, {
                bagId = data.bagId,
                slotIndex = data.slotIndex,
                itemLink = itemLink
            })
        end
    end
    return list
end

function Craft.MarkItem(bagId, slotIndex)
    if FCOIS then
        local itemLinkBag = GetItemLink(bagId, slotIndex)
        LeoTrainer.log("Marking " .. itemLinkBag .. " for research")
        FCOIS.MarkItem(bagId, slotIndex, FCOIS_CON_ICON_RESEARCH, true)
    end
end

local function addItemToLLC(queueIndex, data, budget)
    local itemLabel = data.itemLink .. " (" .. data.researchName .. ")"

    local craftLines = Craft.namesToPatternIndexes and Craft.namesToPatternIndexes[data.craft] and Craft.namesToPatternIndexes[data.craft]["lines"]
    local patternIndex = craftLines and craftLines[data.line]
    if not patternIndex then
        LeoTrainer.log("Cannot craft " .. itemLabel .. ": pattern not found at this station. Item remains in queue.")
        return false
    end
    data.patternIndex = patternIndex

    if budget.freeSlots <= 0 then
        LeoTrainer.log("Cannot craft " .. itemLabel .. ": backpack is full. Item remains in queue.")
        return false
    end

    local matName, _, matReq = GetSmithingPatternMaterialItemInfo(data.patternIndex, data.materialIndex)
    data.materialQuantity = matReq

    local matKey = data.patternIndex .. ":" .. data.materialIndex
    local usedMats = budget.mats[matKey] or 0
    local curMats = GetCurrentSmithingMaterialItemCount(data.patternIndex, data.materialIndex) - usedMats
    if curMats < data.materialQuantity then
        local diff = data.materialQuantity - math.max(curMats, 0)
        local displayMat = (matName and matName ~= "") and zo_strformat(SI_TOOLTIP_ITEM_NAME, matName) or "material"
        LeoTrainer.log("Cannot craft " .. itemLabel .. ": not enough " .. displayMat .. " (need " .. diff .. " more). Item remains in queue.")
        return false
    end

    local traitItemIndex = data.traitIndex + 1
    if traitItemIndex > 1 then
        local usedTraits = budget.traits[traitItemIndex] or 0
        local curTraits = GetCurrentSmithingTraitItemCount(traitItemIndex) - usedTraits
        if curTraits < 1 then
            local _, traitMatName = GetSmithingTraitItemInfo(traitItemIndex)
            local displayTrait = (traitMatName and traitMatName ~= "") and zo_strformat(SI_TOOLTIP_ITEM_NAME, traitMatName) or "trait material"
            LeoTrainer.log("Cannot craft " .. itemLabel .. ": not enough " .. displayTrait .. " (need 1 more). Item remains in queue.")
            return false
        end
    end

    data.itemStyleId = Craft.MaxStyle(data.patternIndex, budget.styles)
    if data.itemStyleId == -1 and data.craft ~= CRAFTING_TYPE_JEWELRYCRAFTING then
        LeoTrainer.log("Cannot craft " .. itemLabel .. ": no known racial style material available. Item remains in queue.")
        return false
    end

    budget.freeSlots = budget.freeSlots - 1
    budget.mats[matKey] = usedMats + data.materialQuantity
    if traitItemIndex > 1 then
        budget.traits[traitItemIndex] = (budget.traits[traitItemIndex] or 0) + 1
    end
    if data.craft ~= CRAFTING_TYPE_JEWELRYCRAFTING and data.itemStyleId ~= -1 then
        budget.styles[data.itemStyleId] = (budget.styles[data.itemStyleId] or 0) + 1
    end

    LeoTrainer.log("Crafting " .. itemLabel .. " ...")

    LeoTrainer.LLC:CraftSmithingItem(
        data.patternIndex,
        data.materialIndex,
        data.materialQuantity,
        data.itemStyleId,
        traitItemIndex,
        data.useUniversalStyleItem,
        nil,
        nil,
        ITEM_FUNCTIONAL_QUALITY_NORMAL,
        true,
        queueIndex
    )

    return true
end

local function isTrainerMatch(trainer, currentKey)
    if trainer == "Anyone" then return true end
    if not trainer or not currentKey then return false end
    if tostring(trainer) == tostring(currentKey) then return true end

    local cleanPlayerName = zo_strformat("<<1>>", GetUnitName("player"))
    if tostring(trainer) == cleanPlayerName then return true end

    if LeoAltholic.GetCharByName then
        local char = LeoAltholic.GetCharByName(trainer)
        local charKey = char and LeoTrainer.GetCharacterId and LeoTrainer.GetCharacterId(char)
        if charKey and tostring(charKey) == tostring(currentKey) then
            return true
        end
    end

    if LeoAltholic.ExportCharacters then
        for _, char in pairs(LeoAltholic.ExportCharacters()) do
            local charKey = LeoTrainer.GetCharacterId and LeoTrainer.GetCharacterId(char)
            if charKey and tostring(charKey) == tostring(currentKey) then
                if char.bio and (tostring(char.bio.id) == tostring(trainer) or tostring(char.bio.name) == tostring(trainer)) then
                    return true
                end
            end
        end
    end

    return false
end

local function doesCurrentCrafterKnowTrait(craft, line, trait, currentKey)
    if LeoAltholic.CharKnowsTrait and LeoAltholic.CharKnowsTrait(craft, line, trait) == true then
        return true
    end

    local knownList = LeoTrainer.knowledge
        and LeoTrainer.knowledge[craft]
        and LeoTrainer.knowledge[craft][line]
        and LeoTrainer.knowledge[craft][line][trait]

    if knownList and currentKey then
        for _, knownKey in pairs(knownList) do
            if tostring(knownKey) == tostring(currentKey) then
                return true
            end
        end
    end

    return false
end

local function addItemsToLLC()
    Craft.isCrafting = false
    local craftSkill = GetCraftingInteractionType()
    local currentKey = LeoTrainer.GetCurrentCharacterKey and LeoTrainer.GetCurrentCharacterKey() or GetCurrentCharacterId()
    local budget = {
        freeSlots = GetNumBagFreeSlots(BAG_BACKPACK),
        mats = {},
        traits = {},
        styles = {},
    }

    for index, data in ipairs(LeoTrainer.data.craftQueue) do
        local canTrainerCraft = isTrainerMatch(data.trainer, currentKey)
        if not data.crafted
            and canTrainerCraft
            and data.craft == craftSkill
            and doesCurrentCrafterKnowTrait(data.craft, data.line, data.trait, currentKey) then
            if addItemToLLC(index, data, budget) then Craft.isCrafting = true end
        end
    end
    if Craft.isCrafting == true then return end

    LeoTrainer.debug("Nothing more to craft at this station.")
    Craft.isCrafting = false
end

function Craft.StillHaveCraftToDo(craftSkill)
    local currentKey = LeoTrainer.GetCurrentCharacterKey and LeoTrainer.GetCurrentCharacterKey() or GetCurrentCharacterId()
    for _, data in pairs(LeoTrainer.data.craftQueue) do
        local canTrainerCraft = isTrainerMatch(data.trainer, currentKey)
        if canTrainerCraft
            and data.craft == craftSkill
            and not data.crafted
            and doesCurrentCrafterKnowTrait(data.craft, data.line, data.trait, currentKey) then
            return true
        end
    end

    return false
end

function Craft.HasAutoWork(craftSkill)
    if craftSkill == CRAFTING_TYPE_ENCHANTING then return false end
    return Craft.StillHaveCraftToDo(craftSkill)
end

function Craft.RemoveCraftedFromQueue(craftSkill)
    local i = 1
    while i <= #LeoTrainer.data.craftQueue do
        if LeoTrainer.data.craftQueue[i].crafted then
            table.remove(LeoTrainer.data.craftQueue, i)
        else
            i = i + 1
        end
    end
    LeoTrainer.LLC:cancelItem(craftSkill)
end

function Craft.OnStationExit(craftSkill)
    Craft.isCrafting = false
    Craft.RemoveCraftedFromQueue(craftSkill)
end

function Craft.StartCraft(craftSkill)
    if LeoTrainerWindowQueuePanelQueueScrollCraftAll then
        LeoTrainerWindowQueuePanelQueueScrollCraftAll:SetState(BSTATE_DISABLED)
    end
    if craftSkill == nil then craftSkill = GetCraftingInteractionType() end
    if craftSkill <= 0 or craftSkill == CRAFTING_TYPE_ENCHANTING or GetCraftingInteractionType() ~= craftSkill then
        LeoTrainer.nextStage()
        return
    end
    if not Craft.namesToPatternIndexes[craftSkill] or not next(Craft.namesToPatternIndexes[craftSkill].lines) then
        Craft.GetPatternIndexes(craftSkill)
    end
    addItemsToLLC()
    if not Craft.isCrafting then
        LeoTrainer.nextStage()
        return
    end
    if SMITHING and SMITHING.modeBar and SMITHING.mode ~= SMITHING_MODE_CREATION then
        ZO_MenuBar_SelectDescriptor(SMITHING.modeBar, SMITHING_MODE_CREATION)
        zo_callLater(function()
            if GetCraftingInteractionType() == craftSkill then
                LibLazyCrafting.craftInteract(1, craftSkill)
            end
        end, 150)
        return
    end
    LibLazyCrafting.craftInteract(1, craftSkill)
end

function Craft.OnStationEnter(craftSkill)
    if craftSkill == CRAFTING_TYPE_ENCHANTING then
        LeoTrainer.nextStage()
        return
    end

    Craft.GetPatternIndexes(craftSkill)

    Craft.isCrafting = false

    if Craft.StillHaveCraftToDo(craftSkill) and LeoTrainer.settings.craft.auto then
        Craft.StartCraft(craftSkill)
        return
    end

    LeoTrainer.nextStage()
end

LeoTrainer.craft = Craft