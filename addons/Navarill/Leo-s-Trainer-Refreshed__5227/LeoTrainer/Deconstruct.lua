local Deconstruct = {
    queue = {},
    keybindStripDescriptor =
    {
        {
            name = "Deconstruct",
            keybind = "LEOTRAINER_DECON",
            callback = function() LeoTrainer.deconstruct.DoDeconstruct() end,
        },
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
    }
}

function Deconstruct.CanItemBeDeconstructed(bagId, slotIndex, itemLink, craftSkill)
    if IsItemPlayerLocked(bagId, slotIndex) then
        return false
    end

    local uid = LeoTrainer.GetItemUniqueIdString and LeoTrainer.GetItemUniqueIdString(bagId, slotIndex)
    if uid and LeoTrainer.data and LeoTrainer.data.reservations and LeoTrainer.data.reservations[uid] then
        return false
    end

    if not FCOIS then return false end

    if itemLink == nil then itemLink = GetItemLink(bagId, slotIndex) end

    local markedDecon = false
    if FCOIS.IsIconEnabled(FCOIS_CON_ICON_DECONSTRUCTION) then
        markedDecon = FCOIS.IsMarked(bagId, slotIndex, FCOIS_CON_ICON_DECONSTRUCTION)
    end

    local markedIntri = false
    if FCOIS.IsIconEnabled(FCOIS_CON_ICON_INTRICATE) then
        markedIntri = FCOIS.IsMarked(bagId, slotIndex, FCOIS_CON_ICON_INTRICATE)
    end

    if not markedDecon and not markedIntri then
        return false
    end

    local hasSet = GetItemLinkSetInfo(itemLink)
    if not LeoTrainer.settings.deconstruct.allowSets and hasSet then
        return false
    end

    if craftSkill > 0 and LeoTrainer.settings.deconstruct.maxQuality[craftSkill] < GetItemFunctionalQuality(bagId, slotIndex) then
        return false
    end

    if bagId ~= BAG_BACKPACK then
        local line = LeoTrainer.CraftToLineSkill(craftSkill)
        local craftLevel = line > 0 and select(8, GetSkillAbilityInfo(SKILL_TYPE_TRADESKILL, line, 1)) or 0
        local itemLevel = GetItemLinkRequiredLevel(itemLink)
        if LeoTrainer.settings.deconstruct.onlyClosestLevel and craftLevel > 0 and
            (itemLevel / 5 < craftLevel - 3 or itemLevel / 5 > craftLevel + 6) then
            return false
        end
    end

    return true
end

function Deconstruct.HandleItem(bagId, slotIndex, itemLink, craftSkill, suppressLog)
    if bagId ~= BAG_BACKPACK and not LeoTrainer.settings.deconstruct.allowBank then return false end

    if not Deconstruct.CanItemBeDeconstructed(bagId, slotIndex, itemLink, craftSkill) then return false end

    if LeoTrainer.settings.deconstruct.listInChat and not suppressLog then
        local bagName = "Backpack"
        if bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK then bagName = "Bank" end
        LeoTrainer.log("Can be deconstructed: " .. itemLink .. " (" .. bagName .. ")")
    end

    table.insert(Deconstruct.queue, {
        bagId = bagId,
        slotIndex = slotIndex,
        itemLink = itemLink,
        craftSkill = craftSkill,
        uid = LeoTrainer.GetItemUniqueIdString and LeoTrainer.GetItemUniqueIdString(bagId, slotIndex),
        selected = false
    })

    return true
end

function Deconstruct.DoDeconstruct(fromBags)
    if not LeoTrainer.IsInUsableStation() or GetCraftingInteractionType() <= 0 then
        return false
    end

    if IsPerformingCraftProcess() == true
        or (ZO_CraftingUtils_IsPerformingCraftProcess and ZO_CraftingUtils_IsPerformingCraftProcess()) then
        LeoTrainer.debug("Still crafting; skipping deconstruct.")
        return false
    end

    if fromBags == nil then
        fromBags = { BAG_BACKPACK }
        if LeoTrainer.settings.deconstruct.allowBank then
            fromBags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
        end
    end

    local allowedBags = {}
    for _, bagId in ipairs(fromBags) do
        allowedBags[bagId] = true
    end

    local toDecon = {}
    for _, itemData in ipairs(Deconstruct.queue) do
        if allowedBags[itemData.bagId]
            and GetItemId(itemData.bagId, itemData.slotIndex) ~= 0
            and not IsItemPlayerLocked(itemData.bagId, itemData.slotIndex) then
            local currentUid = itemData.uid and LeoTrainer.GetItemUniqueIdString and LeoTrainer.GetItemUniqueIdString(itemData.bagId, itemData.slotIndex)
            if (not itemData.uid) or (currentUid == itemData.uid) then
                table.insert(toDecon, itemData)
            end
        end
    end

    KEYBIND_STRIP:RemoveKeybindButtonGroup(Deconstruct.keybindStripDescriptor)
    Deconstruct.queue = {}

    if #toDecon == 0 then
        return false
    end

    if GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
        and ENCHANTING and ENCHANTING.modeBar
        and ENCHANTING.enchantingMode ~= ENCHANTING_MODE_EXTRACTION then
        ZO_MenuBar_SelectDescriptor(ENCHANTING.modeBar, ENCHANTING_MODE_EXTRACTION)
    end

    PrepareDeconstructMessage()
    for _, itemData in ipairs(toDecon) do
        LeoTrainer.log("Deconstructing " .. itemData.itemLink)
        AddItemToDeconstructMessage(itemData.bagId, itemData.slotIndex, 1)
    end
    SendDeconstructMessage()
    return true
end

function Deconstruct.ShouldDeconstruct(craftSkill)
    local line = LeoTrainer.CraftToLineSkill(craftSkill)
    if line == 0 then return false end
    return GetSkillLineDynamicInfo(SKILL_TYPE_TRADESKILL, line) < 50
end

function Deconstruct.UpdateKeybind(craftSkill)
    if #Deconstruct.queue > 0 and Deconstruct.ShouldDeconstruct(craftSkill) then
        KEYBIND_STRIP:AddKeybindButtonGroup(Deconstruct.keybindStripDescriptor)
    end
end

function Deconstruct.OnStationEnter(craftSkill)
    Deconstruct.UpdateKeybind(craftSkill)
    local done = false
    if LeoTrainer.settings.deconstruct.auto and Deconstruct.ShouldDeconstruct(craftSkill) then
        done = Deconstruct.DoDeconstruct()
    end
    LeoTrainer.nextStage(done)
end

function Deconstruct.OnStationExit(craftSkill)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(Deconstruct.keybindStripDescriptor)
    Deconstruct.queue = {}
end

function Deconstruct.Initialize()
end

LeoTrainer.deconstruct = Deconstruct