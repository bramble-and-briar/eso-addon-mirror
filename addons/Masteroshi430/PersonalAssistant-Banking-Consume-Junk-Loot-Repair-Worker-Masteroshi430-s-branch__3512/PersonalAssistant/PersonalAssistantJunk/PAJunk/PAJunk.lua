-- Local instances of Global tables --
local PA = PersonalAssistant
local PAJ = PA.Junk
local PAC = PA.Constants
local PAHF = PA.HelperFunctions
local PAEM = PA.EventManager
local PAJProfileManager = PA.ProfileManager.PAJunk

-- ---------------------------------------------------------------------------------------------------------------------

local TREASURE_ITEM_TAGS = {
    A_MATTER_OF_LEISURE = {
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_TOYS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_DOLLS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_GAMES),
    },
    A_MATTER_OF_RESPECT = {
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_UTENSILS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_DRINKWARE),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_DISHES_COOKWARE),
    },
    A_MATTER_OF_TRIBUTES = {
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_COSMETICS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_GROOMING),
    },
    THE_COVETOUS_COUNTESS = {
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_COSMETICS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_LINENS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_ACCESSORIES),

        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_DRINKWARE),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_UTENSILS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_DISHES_COOKWARE),

        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_GAMES),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_DOLLS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_STATUES),

        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_WRITINGS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_SCRIVENER),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_MAPS),

        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_RITUAL_OBJECTS),
        GetString(SI_PA_TREASURE_ITEM_TAG_DESC_ODDITIES),
    }
}

local TREASURE_ITEM_TAGS_SET = {}
local TRASH_ITEMIDS_SET = {}

local function _initTreasureItemTagsSet()
    if next(TREASURE_ITEM_TAGS_SET) then return end
    for name, list in pairs(TREASURE_ITEM_TAGS) do
        local set = {}
        for _, val in ipairs(list) do
            set[val] = true
        end
        TREASURE_ITEM_TAGS_SET[name] = set
    end
end

local function _initTrashItemIdsSet()
    if next(TRASH_ITEMIDS_SET) then return end
    TRASH_ITEMIDS_SET.NIBBLES_AND_BITS = {}
    for _, id in ipairs(PAC.JUNK.TRASH_ITEMIDS.NIBBLES_AND_BITS) do
        TRASH_ITEMIDS_SET.NIBBLES_AND_BITS[id] = true
    end
    TRASH_ITEMIDS_SET.MORSELS_AND_PECKS = {}
    for _, id in ipairs(PAC.JUNK.TRASH_ITEMIDS.MORSELS_AND_PECKS) do
        TRASH_ITEMIDS_SET.MORSELS_AND_PECKS[id] = true
    end
end

local SELL_FENCE_ITEMS_INTERVAL_MS = 25
local SELL_FENCE_CALL_LATER_FUNCTION_NAME = "CallLaterFunction_SellFence"

local SELL_MERCHANT_ITEMS_INTERVAL_MS = 25
local SELL_MERCHANT_CALL_LATER_FUNCTION_NAME = "CallLaterFunction_SellMerchant"

local GET_MONEY_AND_USED_SLOTS_INTERVAL_MS = 100
local GET_MONEY_AND_USED_SLOTS_TIMEOUT_MS = 1000
local CALL_LATER_FUNCTION_NAME = "CallLaterFunction_GetMoneyAndUsedSlots"

local function _getUniqueUpdateIdentifier()
    return CALL_LATER_FUNCTION_NAME
end

local function _getUniqueSellFenceUpdateIdentifier(bagId, slotIndex)
    return SELL_FENCE_CALL_LATER_FUNCTION_NAME .. bagId .. "_" .. slotIndex
end

local function _getUniqueSellMerchantUpdateIdentifier(bagId, slotIndex)
    return SELL_MERCHANT_CALL_LATER_FUNCTION_NAME .. bagId .. "_" .. slotIndex
end

local function _printFenceSellTransactionTimeoutMessage(resetTimeSeconds)
    local resetTimeHours = PAHF.round(resetTimeSeconds / 3600, 0)
    if resetTimeHours >= 1 then
        PAJ.println(SI_PA_CHAT_JUNK_FENCE_LIMIT_HOURS, resetTimeHours)
    else
        local resetTimeMinutes = PAHF.round(resetTimeSeconds / 60, 0)
        PAJ.println(SI_PA_CHAT_JUNK_FENCE_LIMIT_MINUTES, resetTimeMinutes)
    end
end

local function _giveDelayedDiffSoldItemsFeedback(moneyBefore, itemCountInBagBefore)
    -- before starting make sure any already registered UpdateEvent is unregistered to not run them in parallel
    local identifier = _getUniqueUpdateIdentifier()
    EVENT_MANAGER:UnregisterForUpdate(identifier)
    local startGameTime = GetGameTimeMilliseconds()
    -- now register for the interval
    EVENT_MANAGER:RegisterForUpdate(identifier, GET_MONEY_AND_USED_SLOTS_INTERVAL_MS,
        function()
            -- check what the difference in money is
            local currentMoney = GetCurrentMoney()
            local moneyDiff = currentMoney - moneyBefore;
            local numBagUsedSlots = GetNumBagUsedSlots(BAG_BACKPACK)
            local itemCountInBagDiff = itemCountInBagBefore - numBagUsedSlots
            local passedGameTime = GetGameTimeMilliseconds() - startGameTime

            if moneyDiff > 0 or itemCountInBagDiff > 0 or passedGameTime > GET_MONEY_AND_USED_SLOTS_TIMEOUT_MS then
                EVENT_MANAGER:UnregisterForUpdate(identifier)
                PAJ.debugln('_giveSoldJunkFeedback took approx. %d ms (-%d items, +%d gold)', passedGameTime, itemCountInBagDiff, moneyDiff)

                if itemCountInBagDiff > 0 then
                    -- at least one item was sold (although it might have been worthless(?))
                    local moneyDiffFmt = PAHF.getFormattedCurrency(moneyDiff)
                    if moneyDiff > 0 then
                        -- some valuable items were sold
                        PAJ.println(SI_PA_CHAT_JUNK_SOLD_ITEMS_INFO, moneyDiffFmt)
                    else
                        -- only worthless items were sold
                        PAJ.println(SI_PA_CHAT_JUNK_SOLD_ITEMS_INFO, moneyDiffFmt)
                    end
                else
                    -- no item was sold
                    if moneyDiff > 0 then
                        -- no item was sold, but money appeared out of nowhere
                        -- should not happen :D
                        PAJ.println(PAC.COLORED_TEXTS.PAJ .. ": It's magic! You gained gold without selling junk... we're gonna be rich! (this is an error ;D)")
                    end
                end

                -- after JunkFeedback is given, try to trigger PARepair Callback in case it was registered (if PARepair is enabled)
                if PA.Repair then
                    PAEM.FireCallbacks(PA.Repair.AddonName, EVENT_OPEN_STORE, "OpenStore")
                end
            end
        end)
end

local function _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
    if totalSellCount > 0 then
        -- at least one item was sold (although it might have been worthless(?))
        local totalSellPriceFmt = PAHF.getFormattedCurrency(totalSellPrice)
        if totalSellPrice > 0 then
            -- some valuable items were sold
            PAJ.println(SI_PA_CHAT_JUNK_SOLD_ITEMS_INFO, totalSellPriceFmt)
        else
            -- only worthless items were sold
            PAJ.println(SI_PA_CHAT_JUNK_SOLD_ITEMS_INFO, totalSellPriceFmt)
        end
    else
        -- no item was sold
        if totalSellPrice > 0 then
            -- no item was sold, but money appeared out of nowhere
            -- should not happen :D
            PAJ.println(PAC.COLORED_TEXTS.PAJ .. ": It's magic! You gained gold without selling junk... we're gonna be rich! (this is an error ;D)")
        end
    end

    -- after JunkFeedback is given, try to trigger PARepair Callback in case it was registered (if PARepair is enabled)
    if PA.Repair then
        PAEM.FireCallbacks(PA.Repair.AddonName, EVENT_OPEN_STORE, "OpenStore")
    end
end

local function _requiresIndividualFCOISItemCheck()
    local PAI = PA.Integration
    if PAI and PA.Libs.FCOItemSaver.isFCOISLoadedProperly() then
        local PAIFCOISSavedVars = PAI.SavedVars.FCOItemSaver
        local autoSellMarked = PAIFCOISSavedVars.Sell.autoSellMarked
        local lockedPreventsAutoSell = PAIFCOISSavedVars.Locked.preventAutoSell
        -- if either FCOIS-Integration setting is turned on, return true
        return autoSellMarked or lockedPreventsAutoSell
    end
    -- in all other cases, it is not needed
    return false
end

local function _isSellToMerchantItemNotQuestExcluded(specializedItemType, itemLink)
    local PAJunkSavedVars = PAJ.SavedVars
    if specializedItemType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH and PAJunkSavedVars.QuestProtection.NewLifeFestival.excludeRareFish  then --and not IsItemLinkBound(itemLink)
	    local ItemId = GetItemLinkItemId(itemLink)
	    if ItemId >= 100393 and ItemId <= 100395 then  -- Histmuck Blobfin, Shadowfen Creeping Leech, Black Marsh Cucumber
           return false
		end
    end
    -- no match so far means that the SellToMerchant item is NOT excluded
    return true
end

local function _sellStolenItemToFence(bagCache, startIndex, totalSellPrice, totalSellCount)
    if not PA.WindowStates.isFenceClosed then
        local sellStartGameTime = GetGameTimeMilliseconds()
        local itemDataToSell = bagCache[startIndex]
        local bagId = itemDataToSell.bagId
        local slotIndex = itemDataToSell.slotIndex
        local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
        local sellPriceStolen = GetItemSellValueWithBonuses(bagId, slotIndex)
        local sellInformation = GetItemLinkSellInformation(itemLink)
        if sellInformation == ITEM_SELL_INFORMATION_CANNOT_SELL then
            -- show message to player that Item cannot be sold because ESO says so
            PAJ.println(SI_PA_CHAT_JUNK_CANNOT_SELL_ITEM, itemLink)
            -- if item cannot be sold; continue with the next (if there are more)
            local newStartIndex = startIndex + 1
            if newStartIndex <= #bagCache then
                -- yes, continue loop
                _sellStolenItemToFence(bagCache, newStartIndex, totalSellPrice, totalSellCount)
            else
                -- no, finish loop; after everything is sold, give feedback about the changes
                _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
            end
        elseif sellPriceStolen <= 0 then
            -- show message to player that Item cannot be sold because a Fence does not accept zero-value items
            PAJ.println(SI_PA_CHAT_JUNK_FENCE_ITEM_WORTHLESS, itemLink)
            -- if item cannot be sold; continue with the next (if there are more)
            local newStartIndex = startIndex + 1
            if newStartIndex <= #bagCache then
                -- yes, continue loop
                _sellStolenItemToFence(bagCache, newStartIndex, totalSellPrice, totalSellCount)
            else
                -- no, finish loop; after everything is sold, give feedback about the changes
                _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
            end
        else
            -- item can be sold to the Fence; continue
            local stackCount = itemDataToSell.stackCount
            local totalSells, sellsUsedBefore = GetFenceSellTransactionInfo()
            SellInventoryItem(bagId, slotIndex, stackCount)
            -- ---------------------------------------------------------------------------------------------------------
            -- Now "wait" until the item sell has been complete/confirmed, or the limit is reached (or until fence is closed!)
            local identifier = _getUniqueSellFenceUpdateIdentifier(bagId, slotIndex)
            EVENT_MANAGER:RegisterForUpdate(identifier, SELL_FENCE_ITEMS_INTERVAL_MS,
                function()
                    -- check if the item is still in the bag
                    local itemId = GetItemId(bagId, slotIndex)
                    local _, sellsUsed, resetTimeSeconds = GetFenceSellTransactionInfo()
                    if itemId <= 0 or sellsUsed > sellsUsedBefore or sellsUsed == totalSells or PA.WindowStates.isFenceClosed then
                        -- if item is gone, limit reached, or fence closed stop the interval
                        EVENT_MANAGER:UnregisterForUpdate(identifier)
                        local sellFinishGameTime = GetGameTimeMilliseconds()
                        PAHF.debuglnAuthor("totalSells=%d, sellsUsed=%d, resetTimeSeconds=%d, took %d ms", totalSells, sellsUsed, resetTimeSeconds, (sellFinishGameTime - sellStartGameTime))
                        totalSellPrice = totalSellPrice + (sellPriceStolen * stackCount)
                        totalSellCount = totalSellCount + 1
                        if sellsUsed == totalSells then
                            -- limit reached! print a message and stop
                            _printFenceSellTransactionTimeoutMessage(resetTimeSeconds)
                            -- after limit is reached, also give feedback about the changes
                            _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
                        else
                            -- limit not yet reached, check if there are more items to be sold
                            local newStartIndex = startIndex + 1
                            if newStartIndex <= #bagCache then
                                -- yes, continue loop
                                _sellStolenItemToFence(bagCache, newStartIndex, totalSellPrice, totalSellCount)
                            else
                                -- no, finish loop; after everything is sold, give feedback about the changes
                                _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
                            end
                        end
                    end
                end)
            -- ---------------------------------------------------------------------------------------------------------
        end
    else
        -- if Fence has been closed, also display the feedback message
        _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
    end
end

local function _sellItemToMerchant(bagCache, startIndex, totalSellPrice, totalSellCount)
    if not PA.WindowStates.isStoreClosed then
        local sellStartGameTime = GetGameTimeMilliseconds()
        local itemDataToSell = bagCache[startIndex]
        local bagId = itemDataToSell.bagId
        local slotIndex = itemDataToSell.slotIndex
        local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
        local sellInformation = GetItemLinkSellInformation(itemLink)
        if sellInformation == ITEM_SELL_INFORMATION_CANNOT_SELL then
            -- show message to player that Item cannot be sold because ESO says so
            PAJ.println(SI_PA_CHAT_JUNK_CANNOT_SELL_ITEM, itemLink)
            -- if item cannot be sold; continue with the next (if there are more)
            local newStartIndex = startIndex + 1
            if newStartIndex <= #bagCache then
                -- yes, continue loop
                _sellItemToMerchant(bagCache, newStartIndex, totalSellPrice, totalSellCount)
            else
                -- no, finish loop; after everything is sold, give feedback about the changes
                _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
            end
        else
            local _, _, sellPrice = GetItemInfo(bagId, slotIndex)
            local stackCount = itemDataToSell.stackCount
            SellInventoryItem(bagId, slotIndex, stackCount)
            -- ---------------------------------------------------------------------------------------------------------
            -- Now "wait" until the item sell has been complete/confirmed, or the limit is reached (or until merchant is closed!)
            local identifier = _getUniqueSellMerchantUpdateIdentifier(bagId, slotIndex)
            EVENT_MANAGER:RegisterForUpdate(identifier, SELL_MERCHANT_ITEMS_INTERVAL_MS,
                function()
                    -- check if the item is still in the bag
                    local itemId = GetItemId(bagId, slotIndex)
                    if itemId <= 0 or PA.WindowStates.isStoreClosed then
                        -- if item is gone, or merchant closed stop the interval
                        EVENT_MANAGER:UnregisterForUpdate(identifier)
                        local sellFinishGameTime = GetGameTimeMilliseconds()
                        PAHF.debuglnAuthor("selling item took %d ms", (sellFinishGameTime - sellStartGameTime))
                        totalSellPrice = totalSellPrice + sellPrice
                        totalSellCount = totalSellCount + 1
                        -- check if there are more items to be sold
                        local newStartIndex = startIndex + 1
                        if newStartIndex <= #bagCache then
                            -- yes, continue loop
                            _sellItemToMerchant(bagCache, newStartIndex, totalSellPrice, totalSellCount)
                        else
                            -- no, finish loop; after everything is sold, give feedback about the changes
                            _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
                        end
                    end
                end)
            -- ---------------------------------------------------------------------------------------------------------
        end
    else
        -- if Merchant has been closed, also display the feedback message
        _giveImmediateSoldItemsFeedback(totalSellPrice, totalSellCount)
    end
end

-- ---------------------------------------------------------------------------------------------------------------------

local function _OnFenceOpenInternal(dynamicComparator)
    -- check if limit already reached
    local totalSells, sellsUsed, resetTimeSeconds = GetFenceSellTransactionInfo()
    if sellsUsed < totalSells then
        -- limit not yet reached; get all items to loop through the stolen/junk ones
        local bagCache = SHARED_INVENTORY:GenerateFullSlotData(dynamicComparator, BAG_BACKPACK)
        PAJ.debugln("_OnFenceOpenInternal.#bagCache = " .. tostring(#bagCache))
        if #bagCache > 0 then
		    -- order bagCache by item value 
			if #bagCache > 1 then
			   table.sort(bagCache, function (k1, k2) return k1.sellPrice  > k2.sellPrice end) -- Sell most valuable items first 25/06/2023
			end
            -- after sellink junk, give feedback about the changes
            _sellStolenItemToFence(bagCache, 1, 0, 0) -- startIndex = 1, totalSellPrice = 0, totalSellCount = 0
        end
    else
        -- limit already reached when fence was opened; since nothing was sold no soldJunkFeedback needed!
        _printFenceSellTransactionTimeoutMessage(resetTimeSeconds)
    end
end

local function _OnShopOpenInternal(dynamicComparator)
    -- get all items that can be sold
    local bagCache = SHARED_INVENTORY:GenerateFullSlotData(dynamicComparator, BAG_BACKPACK)
    PAJ.debugln("_OnShopOpenInternal.#bagCache = " .. tostring(#bagCache))
    if #bagCache > 0 then
        _sellItemToMerchant(bagCache, 1, 0, 0) -- startIndex = 1, totalSellPrice = 0, totalSellCount = 0
    elseif PA.Repair then
        -- nothing to sell: still trigger the PARepair callback (if registered)
        PAEM.FireCallbacks(PA.Repair.AddonName, EVENT_OPEN_STORE, "OpenStore")
    end
end


-- =====================================================================================================================

--- Returns the sell value (incl. haggling bonus for stolen items) and the functional item quality
---@param bagId number the id of the bag where the item is
---@param slotIndex number the id of the slot where the item is
---@return number, number the sell value (incl. haggling bonus for stolen items), the functional item quality
local function _getSellValueAndQuality(bagId, slotIndex)
    local itemQuality = GetItemFunctionalQuality(bagId, slotIndex)
    -- check if the item is stolen
    local isStolen = IsItemStolen(bagId, slotIndex)
    if isStolen then
        -- if stolen, get the sell price incl. haggling bonus
        local sellValue = GetItemSellValueWithBonuses(bagId, slotIndex)
        return sellValue, itemQuality
    else
        -- if not stolen, just get the regular sell price
        local _, _, sellPrice = GetItemInfo(bagId, slotIndex)
        return sellPrice, itemQuality
    end
end

-- ---------------------------------------------------------------------------------------------------------------------

local function _destroyStolenItemIfCriteriaMatch(bagId, slotIndex, itemLink)
    local PAJunkSavedVars = PAJ.SavedVars
    -- get the sellValue and itemQuality
    local sellValue, itemQuality = _getSellValueAndQuality(bagId, slotIndex)
    -- and check if both values are at or below the threshold
    if sellValue <= PAJunkSavedVars.AutoDestroy.destroyMaxStolenValueThreshold and itemQuality <= PAJunkSavedVars.AutoDestroy.destroyMaxStolenQualityThreshold then
        local learnableStatus = PAHF.getItemLinkLearnableStatus(itemLink)
        if learnableStatus == nil or learnableStatus == PAC.LEARNABLE.KNOWN then
            -- if the item has no learnableStatus, or is already known then consider it safe for deletion
            local itemSoundCategory = GetItemSoundCategory(bagId, slotIndex)
            local itemLinkExt = PAHF.getIconExtendedItemLink(itemLink)
            local _, stackCount = GetItemInfo(bagId, slotIndex)
            local sellValueFmt = PAHF.getFormattedCurrency(sellValue, CURT_MONEY, true)
            -- execute main action
            DestroyItem(bagId, slotIndex)
            -- inform player
            PlayItemSound(itemSoundCategory, ITEM_SOUND_ACTION_DESTROY)
            -- with a matching text
            PAJ.println(SI_PA_CHAT_JUNK_DESTROYED_CRITERIA_MATCH, stackCount, itemLinkExt, sellValueFmt)
            return true
        else
            PAJ.debugln("Did not destroy because stolen item is LEARNABLE")
        end
    end
    return false -- was not destroyed
end

local function _destroyItemIfCriteriaMatch(bagId, slotIndex, itemLink)
    local PAJunkSavedVars = PAJ.SavedVars
    -- get the sellValue and itemQuality
    local sellValue, itemQuality = _getSellValueAndQuality(bagId, slotIndex)
    -- and check if both values are at or below the threshold
    if sellValue <= PAJunkSavedVars.AutoDestroy.destroyMaxValueThreshold and itemQuality <= PAJunkSavedVars.AutoDestroy.destroyMaxQualityThreshold then
        local learnableStatus = PAHF.getItemLinkLearnableStatus(itemLink)
        if learnableStatus == nil or learnableStatus == PAC.LEARNABLE.KNOWN then
            -- if the item has no learnableStatus, or is already known then consider it safe for deletion
            local itemSoundCategory = GetItemSoundCategory(bagId, slotIndex)
            local itemLinkExt = PAHF.getIconExtendedItemLink(itemLink)
            local _, stackCount = GetItemInfo(bagId, slotIndex)
            local sellValueFmt = PAHF.getFormattedCurrency(sellValue, CURT_MONEY, true)
            -- execute main action
            DestroyItem(bagId, slotIndex)
            -- inform player
            PlayItemSound(itemSoundCategory, ITEM_SOUND_ACTION_DESTROY)
            -- with a matching text
            PAJ.println(SI_PA_CHAT_JUNK_DESTROYED_CRITERIA_MATCH, stackCount, itemLinkExt, sellValueFmt)
            return true
        else
            PAJ.debugln("Did not destroy because item is LEARNABLE")
        end
    end
    return false -- was not destroyed
end

local function _markItemAsJunkIfPossible(bagId, slotIndex, itemLink, markAsJunkSuccessMessageKey)
    PAJ.debugln("_markItemAsJunkIfPossible: %s", itemLink)
    -- Check if ESO allows the item to be marked as junk
    if PAHF.CanItemBeMarkedAsJunkExt(bagId, slotIndex) then
        -- Item should be marked as JUNK
        SetItemIsJunk(bagId, slotIndex, true)
        PlaySound(SOUNDS.INVENTORY_ITEM_JUNKED)
        -- prepare additional icons if needed
        local itemLinkExt = PAHF.getIconExtendedItemLink(itemLink)
        -- print provided success message
        PAJ.println(markAsJunkSuccessMessageKey, itemLinkExt)
        return true
    else
        PAJ.debugln("CanItemBeMarkedAsJunk == false")
    end
    -- print failure message
    -- TODO: to be implemented
    return false -- was not marked as junk
end

local function _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, markAsJunkSuccessMessageKey)
    local itemId = GetItemId(bagId, slotIndex)
    if itemId == 33235 or itemId == 223701 or itemId == 224302 then -- exclude Wabbajack & nowhere keys
        return
    end
    local PAJunkSavedVars = PAJ.SavedVars
    local isItemDestroyed = false
    local isStolen = IsItemStolen(bagId, slotIndex)
    if isStolen and PAJunkSavedVars.AutoDestroy.destroyStolenJunk then
        isItemDestroyed = _destroyStolenItemIfCriteriaMatch(bagId, slotIndex, itemLink)
    elseif (not isStolen) and PAJunkSavedVars.AutoDestroy.destroyJunk then
        isItemDestroyed = _destroyItemIfCriteriaMatch(bagId, slotIndex, itemLink)
    end
    if isItemDestroyed then
        return true
    end
    return _markItemAsJunkIfPossible(bagId, slotIndex, itemLink, markAsJunkSuccessMessageKey)
end

-- ---------------------------------------------------------------------------------------------------------------------

local function _canWeaponArmorJewelryBeMarkedAsJunk(savedVarsGroup, itemLink, itemQuality)
    if savedVarsGroup ~= nil and PA.HelperFunctions.istable(savedVarsGroup) then
        local qualityThreshold = savedVarsGroup.autoMarkQualityThreshold
        if qualityThreshold ~= PAC.ITEM_QUALITY.DISABLED and itemQuality <= qualityThreshold then
            -- quality threshold would be reached, check other includes now
            local hasSet = GetItemLinkSetInfo(itemLink, false)
            if not hasSet or (hasSet and savedVarsGroup.autoMarkIncludingSets) then
                local itemTraitType = GetItemLinkTraitType(itemLink)
                if itemTraitType == ITEM_TRAIT_TYPE_NONE then
                    -- if the item has passed the quality-check and the set-check, and has no traits then it can be marked as junk
                    return true
                else
                    local canBeResearched = CanItemLinkBeTraitResearched(itemLink)
                    if (not canBeResearched and savedVarsGroup.autoMarkKnownTraits) or (canBeResearched and savedVarsGroup.autoMarkUnknownTraits) then
                        local isIntricateTrait = PAHF.isItemLinkIntricateTraitType(itemLink)
                        local isOrnateTrait = PAHF.isItemLinkOrnateTraitType(itemLink)
                        if (not isIntricateTrait or (isIntricateTrait and savedVarsGroup.autoMarkIntricateTrait))
                                and (not isOrnateTrait or (isOrnateTrait and savedVarsGroup.autoMarkOrnate)) then
                            return true
                        end
                    end
                end
            end
        end
    end
    -- if unknown or no match, return false
    return false
end

local function _isTrashItemNotQuestExcluded(bagId, slotIndex)
    _initTrashItemIdsSet()
    local PAJunkSavedVars = PAJ.SavedVars
    local itemId = GetItemId(bagId, slotIndex)
    -- check Quest: Nibbles and Bits
    if PAJunkSavedVars.QuestProtection.ClockworkCity.excludeNibblesAndBits then
        if TRASH_ITEMIDS_SET.NIBBLES_AND_BITS[itemId] then return false end
    end
    -- check Quest: Morsels and Pecks
    if PAJunkSavedVars.QuestProtection.ClockworkCity.excludeMorselsAndPecks then
        if TRASH_ITEMIDS_SET.MORSELS_AND_PECKS[itemId] then return false end
    end
    -- no match so far means that the trash items is NOT excluded
    return true
end

local function _isTreasureItemNotQuestExcluded(itemLink)
    _initTreasureItemTagsSet()
    local PAJunkSavedVars = PAJ.SavedVars
    local numItemTags = GetItemLinkNumItemTags(itemLink)
    for itemTagIndex = 1, numItemTags do
        local itemTagDescription, itemTagCategory = GetItemLinkItemTagInfo(itemLink, itemTagIndex)
        local itemTagDescriptionFmt = zo_strformat("<<1>>", itemTagDescription, 1)
        if itemTagCategory == TAG_CATEGORY_TREASURE_TYPE then
            -- check Quest: A Matter of Leisure
            if PAJunkSavedVars.QuestProtection.ClockworkCity.excludeAMatterOfLeisure then
                if TREASURE_ITEM_TAGS_SET.A_MATTER_OF_LEISURE[itemTagDescriptionFmt] then return false end
            end
            -- check Quest: A Matter of Respect
            if PAJunkSavedVars.QuestProtection.ClockworkCity.excludeAMatterOfRespect then
                if TREASURE_ITEM_TAGS_SET.A_MATTER_OF_RESPECT[itemTagDescriptionFmt] then return false end
            end
            -- check Quest: A Matter of Tributes
            if PAJunkSavedVars.QuestProtection.ClockworkCity.excludeAMatterOfTributes then
                if TREASURE_ITEM_TAGS_SET.A_MATTER_OF_TRIBUTES[itemTagDescriptionFmt] then return false end
            end
            -- check Quest: The Covetous Countess
            if PAJunkSavedVars.QuestProtection.ThievesGuild.excludeTheCovetousCountess then
                if TREASURE_ITEM_TAGS_SET.THE_COVETOUS_COUNTESS[itemTagDescriptionFmt] then return false end
            end
        end
    end
    -- no match so far means that the trash item is NOT excluded
    return true
end

local function _OnInventorySingleSlotUpdateInternal(bagId, slotIndex, itemLink, isNewItem, stackCountChange)
    PAJ.debugln("_OnInventorySingleSlotUpdateInternal bagId=%d, slotIndex=%d, itemLink=%s, isNewItem=%s, stackCountChange=%d", bagId, slotIndex, itemLink, tostring(isNewItem), stackCountChange)
    local PAJunkSavedVars = PAJ.SavedVars
    local _marked = false
    -- check if auto-marking is enabled for standard items (standard items only marked as junk if 'new')
    if PAJunkSavedVars.autoMarkAsJunkEnabled and isNewItem then -- maybe remove isnewitem if items are still excluded ? 
        PAJ.debugln("Check if to be junked: %s", itemLink)
        local itemType, specializedItemType = GetItemType(bagId, slotIndex)
        local isStolen = IsItemStolen(bagId, slotIndex)
        if isStolen then
            -- -------------------------------------------------------------------------------------------------
            -- all rules for stolen items
            if itemType == ITEMTYPE_WEAPON or itemType == ITEMTYPE_ARMOR then
                -- heck the individual equipTypes
                if itemType == ITEMTYPE_WEAPON and PAJunkSavedVars.Stolen.weapons then
                    -- handle WEAPONS
                    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
                elseif itemType == ITEMTYPE_ARMOR then
                    local itemEquipType = GetItemLinkEquipType(itemLink)
                    if (itemEquipType == EQUIP_TYPE_RING or itemEquipType == EQUIP_TYPE_NECK) and PAJunkSavedVars.Stolen.jewelries then
                        -- handle JEWELRY
                        _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
                    elseif PAJunkSavedVars.Stolen.apparels then
                        -- handle APPAREL
                        _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
                    end
                end
            elseif (itemType == ITEMTYPE_TRASH or specializedItemType == SPECIALIZED_ITEMTYPE_TRASH) and PAJunkSavedVars.Stolen.trash then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif itemType == ITEMTYPE_STYLE_MATERIAL and PAJunkSavedVars.Stolen.styleMaterials then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif (itemType == ITEMTYPE_ARMOR_TRAIT or itemType == ITEMTYPE_WEAPON_TRAIT or itemType == ITEMTYPE_JEWELRY_RAW_TRAIT or itemType == ITEMTYPE_JEWELRY_TRAIT) and PAJunkSavedVars.Stolen.traitItems then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif itemType == ITEMTYPE_LURE and PAJunkSavedVars.Stolen.lures then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif itemType == ITEMTYPE_INGREDIENT and PAJunkSavedVars.Stolen.ingredients then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif itemType == ITEMTYPE_FOOD and PAJunkSavedVars.Stolen.food then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif itemType == ITEMTYPE_DRINK and PAJunkSavedVars.Stolen.drinks then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif (itemType == ITEMTYPE_POISON_BASE or itemType == ITEMTYPE_POTION_BASE) and PAJunkSavedVars.Stolen.solvents then
                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
            elseif (itemType == ITEMTYPE_TREASURE and specializedItemType == SPECIALIZED_ITEMTYPE_TREASURE) and PAJunkSavedVars.Stolen.treasures then
                if _isTreasureItemNotQuestExcluded(itemLink) then
                    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_STOLEN)
                else
                    PAHF.debuglnAuthor("Skipped %s because needed for Quest", itemLink)
                end
            end
        else
            -- -------------------------------------------------------------------------------------------------
            -- all rules for NOT stolen items
            local itemQuality = GetItemFunctionalQuality(bagId, slotIndex)
            local sellInformation = GetItemLinkSellInformation(itemLink)
            if itemType == ITEMTYPE_TRASH or specializedItemType == SPECIALIZED_ITEMTYPE_TRASH then
                if PAJunkSavedVars.Trash.autoMarkTrash then
                    if _isTrashItemNotQuestExcluded(bagId, slotIndex) then
                        _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_TRASH)
                    else
                        PAHF.debuglnAuthor("Skipped %s because needed for Quest", itemLink)
                    end
                end
            elseif PAHF.isItemForCompanion(bagId, slotIndex) then
                -- must be checked BEFORE the weapon/armor branch, as companion items are of type WEAPON/ARMOR
                local companionThreshold = PAJunkSavedVars.Miscellaneous.autoMarkCompanionItemsQualityThreshold
                if companionThreshold ~= PAC.ITEM_QUALITY.DISABLED and itemQuality <= companionThreshold then
                    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_QUALITY)
                end
            elseif itemType == ITEMTYPE_WEAPON or itemType == ITEMTYPE_ARMOR then
                local itemTrait = GetItemTrait(bagId, slotIndex)
                -- check if it has the [Ornate] trait and can be marked as junk or not
                if itemTrait == ITEM_TRAIT_TYPE_WEAPON_ORNATE and PAJunkSavedVars.Weapons.autoMarkOrnate or
                        itemTrait == ITEM_TRAIT_TYPE_ARMOR_ORNATE and PAJunkSavedVars.Armor.autoMarkOrnate or
                        itemTrait == ITEM_TRAIT_TYPE_JEWELRY_ORNATE and PAJunkSavedVars.Jewelry.autoMarkOrnate then
					
                    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_ORNATE)
					
				elseif 	itemTrait == ITEM_TRAIT_TYPE_WEAPON_INTRICATE and PAJunkSavedVars.Weapons.autoMarkIntricateTrait or
                        itemTrait == ITEM_TRAIT_TYPE_ARMOR_INTRICATE and PAJunkSavedVars.Armor.autoMarkIntricateTrait  or
                        itemTrait == ITEM_TRAIT_TYPE_JEWELRY_INTRICATE and PAJunkSavedVars.Jewelry.autoMarkIntricateTrait then
					    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_INTRICATE)	
                else
                    -- if it is NOT with [Ornate] trait, check more detailed the individual equipTypes
                    if itemType == ITEMTYPE_WEAPON and PAJunkSavedVars.Weapons.autoMarkQualityThreshold ~= PAC.ITEM_QUALITY.DISABLED then
                        -- handle WEAPONS
                        if _canWeaponArmorJewelryBeMarkedAsJunk(PAJunkSavedVars.Weapons, itemLink, itemQuality) then
                            _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_QUALITY)
                        end
                    elseif itemType == ITEMTYPE_ARMOR then
                        local itemEquipType = GetItemLinkEquipType(itemLink)
                        if itemEquipType == EQUIP_TYPE_RING or itemEquipType == EQUIP_TYPE_NECK then
                            -- handle JEWELRY
                            if _canWeaponArmorJewelryBeMarkedAsJunk(PAJunkSavedVars.Jewelry, itemLink, itemQuality) then
                                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_QUALITY)
                            end
                        else
                            -- handle APPAREL
                            if _canWeaponArmorJewelryBeMarkedAsJunk(PAJunkSavedVars.Armor, itemLink, itemQuality) then
                                _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_QUALITY)
                            end
                        end
                    end
                end
            elseif (itemType == ITEMTYPE_GLYPH_ARMOR or itemType == ITEMTYPE_GLYPH_JEWELRY or itemType == ITEMTYPE_GLYPH_WEAPON) and
                    PAJunkSavedVars.Miscellaneous.autoMarkGlyphQualityThreshold ~= PAC.ITEM_QUALITY.DISABLED then
                if itemQuality <= PAJunkSavedVars.Miscellaneous.autoMarkGlyphQualityThreshold then
                    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_QUALITY)
                end
            elseif itemType == ITEMTYPE_TREASURE and specializedItemType == SPECIALIZED_ITEMTYPE_TREASURE and PAJunkSavedVars.Miscellaneous.autoMarkTreasure then
                if _isTreasureItemNotQuestExcluded(itemLink) then
                    _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_TREASURE)
                else
                    PAHF.debuglnAuthor("Skipped %s because needed for Quest", itemLink)
                end
            elseif sellInformation == ITEM_SELL_INFORMATION_PRIORITY_SELL then
                if PAJunkSavedVars.Collectibles.autoMarkSellToMerchant then
                    if _isSellToMerchantItemNotQuestExcluded(specializedItemType, itemLink) then
                        _marked = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_MERCHANT)
                    else
                        PAHF.debuglnAuthor("Skipped %s becase needed for Quest", itemLink)
                    end
                end
            end
        end
    end

    -- -----------------------------------------------------------------------------------------------------
    -- any custom rules are always checked at the end
    if PAJunkSavedVars.Custom.customItemsEnabled then
        -- check if item has not already been marked
        if _marked == false then
            local paItemId = PAHF.getPAItemIdentifier(bagId, slotIndex)
            if PAHF.isKeyInTable(PAJunkSavedVars.Custom.PAItemIds, paItemId) then
                PAJ.debugln("CustomItem to be marked as junk!")
                local hasBeenMarkedOrDestroyed  = _markItemAsJunkOrAutoDestroyIfPossible(bagId, slotIndex, itemLink, SI_PA_CHAT_JUNK_MARKED_AS_JUNK_PERMANENT)
                if hasBeenMarkedOrDestroyed then
                    PAJunkSavedVars.Custom.PAItemIds[paItemId].junkCount = PAJunkSavedVars.Custom.PAItemIds[paItemId].junkCount + stackCountChange
                    PAJunkSavedVars.Custom.PAItemIds[paItemId].lastJunk = GetTimeStamp()
                end
            end
        end
    end
end

-- -----------------------------------------------
-- Sell all Companions items (to remove when ZoS will allow set companion items as junk)
local function SellCompanionItems()
    local PAJunkSavedVars = PAJ.SavedVars
    local soldCount = 0
    if PAJunkSavedVars.Miscellaneous.autoMarkCompanionItemsQualityThreshold ~= PAC.ITEM_QUALITY.DISABLED then
        local bagpack = SHARED_INVENTORY.bagCache[BAG_BACKPACK]
        for _, slotData in pairs(bagpack) do
            if PAHF.isItemForCompanion(slotData.bagId, slotData.slotIndex) and not IsItemPlayerLocked(slotData.bagId, slotData.slotIndex) then
                local itemQuality = GetItemFunctionalQuality(slotData.bagId, slotData.slotIndex)
                if itemQuality <= PAJunkSavedVars.Miscellaneous.autoMarkCompanionItemsQualityThreshold then
                    local quantity = GetSlotStackSize(slotData.bagId, slotData.slotIndex) or 1
                    SellInventoryItem(slotData.bagId, slotData.slotIndex, quantity)
                    soldCount = soldCount + 1
                end
            end
        end
    end
    return soldCount
end

-- -----------------------------------------------

-- launders/gold already requested in this visit; the game does not reflect them until the server answers
local _pendingLaunders, _pendingLaunderCost = 0, 0

local function CheckAndLaunderItem(bagId, slotIndex, quantity) 
    local totalLaunders, laundersUsed = GetFenceLaunderTransactionInfo()
	local remainingLaunders = totalLaunders - laundersUsed - _pendingLaunders
	if totalLaunders == 0 or remainingLaunders <= 0 then
	    return
	end
	
	if quantity > remainingLaunders then
	    quantity = remainingLaunders
	end
	
	local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
	
	local totalPrice = GetItemLaunderPrice(bagId, slotIndex) * quantity
	local money = PAHF.getFormattedCurrency(totalPrice)
	if GetCurrentMoney() - _pendingLaunderCost >= totalPrice then
	    LaunderItem(bagId, slotIndex, quantity)
	    _pendingLaunders = _pendingLaunders + quantity
	    _pendingLaunderCost = _pendingLaunderCost + totalPrice
		PAJ.println(SI_PA_CHAT_JUNK_AUTO_LAUNDERED, quantity, itemLink, money)
	end
end

-- auto launder
local function AutoLaunder()
     _pendingLaunders, _pendingLaunderCost = 0, 0
     local unitName = GetUnitName("interact")
     local isPirharri = string.find(unitName, "Pirharri", 1, true) ~= nil
	 if isPirharri then
	    return
	 end
	 local totalLaunders, laundersUsed = GetFenceLaunderTransactionInfo()
	 if totalLaunders == 0 or totalLaunders - laundersUsed <= 0 then
		 return
	 end

     local PAJunkSavedVars = PAJ.SavedVars
     if PAJunkSavedVars.autoLaunderEnabled and AreAnyItemsStolen(BAG_BACKPACK) then

         local bagpack = SHARED_INVENTORY.bagCache[BAG_BACKPACK]
         for _, slotData in pairs(bagpack) do
             if IsItemStolen(slotData.bagId, slotData.slotIndex) then
                 local ItemType, SpecializedItemType = GetItemType(slotData.bagId, slotData.slotIndex) 
                 local quantity,_ = GetSlotStackSize(slotData.bagId, slotData.slotIndex) or 1
                 local itemId = GetItemId(slotData.bagId, slotData.slotIndex)

                 if itemId == 30357 and PAJunkSavedVars.AutoLaunder.autoLaunderLockPicks then 
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)  
                 elseif (itemId == 71779 or itemId == 73753 or itemId == 73754) and PAJunkSavedVars.AutoLaunder.autoLaunderEdicts then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif ItemType == ITEMTYPE_SOUL_GEM and PAJunkSavedVars.AutoLaunder.autoLaunderSoulGems then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif (ItemType == ITEMTYPE_INGREDIENT or ItemType == ITEMTYPE_SPICE or ItemType == ITEMTYPE_FLAVORING) and PAJunkSavedVars.AutoLaunder.autoLaunderIngredients then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif (ItemType == ITEMTYPE_BLACKSMITHING_MATERIAL or ItemType == ITEMTYPE_BLACKSMITHING_RAW_MATERIAL or ItemType == ITEMTYPE_CLOTHIER_MATERIAL or
                     ItemType == ITEMTYPE_CLOTHIER_RAW_MATERIAL or ItemType == ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL or ItemType == ITEMTYPE_JEWELRYCRAFTING_MATERIAL or
                     ItemType == ITEMTYPE_RAW_MATERIAL or ItemType == ITEMTYPE_STYLE_MATERIAL or ItemType == ITEMTYPE_WOODWORKING_MATERIAL or
                     ItemType == ITEMTYPE_WOODWORKING_RAW_MATERIAL) and PAJunkSavedVars.AutoLaunder.autoLaunderMaterials then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif (ItemType == ITEMTYPE_WOODWORKING_BOOSTER or ItemType == ITEMTYPE_BLACKSMITHING_BOOSTER or ItemType == ITEMTYPE_CLOTHIER_BOOSTER or
                     ItemType == ITEMTYPE_ENCHANTMENT_BOOSTER or ItemType == ITEMTYPE_JEWELRYCRAFTING_BOOSTER) and PAJunkSavedVars.AutoLaunder.autoLaunderCraftingBoosters then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif (ItemType == ITEMTYPE_ENCHANTING_RUNE_ASPECT or ItemType == ITEMTYPE_ENCHANTING_RUNE_ESSENCE or ItemType == ITEMTYPE_ENCHANTING_RUNE_POTENCY) and
                         PAJunkSavedVars.AutoLaunder.autoLaunderEnchantingRunes then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif (ItemType == ITEMTYPE_GLYPH_ARMOR or ItemType == ITEMTYPE_GLYPH_JEWELRY or ItemType == ITEMTYPE_GLYPH_WEAPON) and
                         PAJunkSavedVars.AutoLaunder.autoLaunderGlyphs then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif ItemType == ITEMTYPE_FURNISHING and PAJunkSavedVars.AutoLaunder.autoLaunderFurnishing then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif ItemType == ITEMTYPE_TREASURE and PAJunkSavedVars.AutoLaunder.autoLaunderTreasures then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif SpecializedItemType == SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP and PAJunkSavedVars.AutoLaunder.autoLaunderTreasureMaps then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)	
                 elseif ItemType == ITEMTYPE_RECIPE and PAJunkSavedVars.AutoLaunder.autoLaunderRecipes then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif ItemType == ITEMTYPE_RACIAL_STYLE_MOTIF and PAJunkSavedVars.AutoLaunder.autoLaunderMotifs then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif (ItemType == ITEMTYPE_CONTAINER or ItemType == ITEMTYPE_CONTAINER_CURRENCY) and PAJunkSavedVars.AutoLaunder.autoLaunderContainers then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 elseif IsItemRepairKit(slotData.bagId, slotData.slotIndex) and PAJunkSavedVars.AutoLaunder.autoLaunderRepairKits then
                      CheckAndLaunderItem(slotData.bagId, slotData.slotIndex, quantity)
                 end
             end
         end   
     end	 
end


-- =====================================================================================================================

local function OnFenceOpen(eventCode, allowSell, allowLaunder)
    PAJ.debugln("PAJunk.OnFenceOpen")
    if PAJProfileManager.hasActiveProfile() then
        -- set the global variable to 'false'
        PA.WindowStates.isFenceClosed = false
		
		-- Do all the autolaunder checks
		if allowLaunder then
		    AutoLaunder()
		end
		
        -- check if auto-sell is enabled
        if allowSell then
            local unitName = GetUnitName("interact")
            local isPirharri = string.find(unitName, "Pirharri", 1, true) ~= nil
            local autoSellJunk = PAJ.SavedVars.autoSellJunk
            local autoSellJunkPirharri = PAJ.SavedVars.autoSellJunkPirharri
            PAJ.debugln("Fence Name = %s", unitName)
            -- fence must either NOT be Pirharri, or if it is Pirharri, the setting must be turned on)
            if not isPirharri or (isPirharri and autoSellJunkPirharri) then
                if _requiresIndividualFCOISItemCheck() then
                    -- both FCOIS and PAIntegration are running and at least one setting is turned on; take the extended logic
                    PAJ.debugln("OnFenceOpen with PAIntegration and FCOIS")
                    local PAFCOISLib = PA.Libs.FCOItemSaver
                    -- check if stolen junk should be sold
                    if autoSellJunk then
                        -- check for stolen junk AND FCOIS markings
                        local sellStolenJunkIncludingFCOISComparator = PAFCOISLib.getSellStolenJunkIncludingFCOISComparator()
                        _OnFenceOpenInternal(sellStolenJunkIncludingFCOISComparator)
                    else
                        -- check only for FCOIS markings
                        local sellStolenFCOISComparator = PAFCOISLib.getSellStolenFCOISComparator()
                        _OnFenceOpenInternal(sellStolenFCOISComparator)
                    end
                else
                    -- either FCOIS or PAIntegration is NOT running, or not setting is turned on; take the default logic
                    PAJ.debugln("OnFenceOpen withOUT PAIntegration and FCOIS")
                    if autoSellJunk then
                        -- check if there is junk to sell (exclude stolen items = false) - or if FCOIS and PAI are enabled
                        if HasAnyJunk(BAG_BACKPACK) then
                            local stolenJunkComparator = PAHF.getStolenJunkComparator()
                            _OnFenceOpenInternal(stolenJunkComparator)
                        end
                    end
                end
            else
                PAJ.debugln("Fence is isPirharri and autoSellJunkPirharri is turned OFF")
            end
        end
    end
end

local function OnShopOpen()
    PAJ.debugln("PAJunk.OnShopOpen")
    if PAJProfileManager.hasActiveProfile() then
        -- set the global variable to 'false'
        PA.WindowStates.isStoreClosed = false
        local autoSellJunk = PAJ.SavedVars.autoSellJunk
        if _requiresIndividualFCOISItemCheck() then
            -- both FCOIS and PAIntegration are running and at least one setting is turned on; take the extended logic
            PAJ.debugln("OnShopOpen with PAIntegration and FCOIS")
            local PAFCOISLib = PA.Libs.FCOItemSaver
            -- check if junk should be sold
            if autoSellJunk then
                -- checkf for junk AND FCOIS markings
                local sellStolenJunkIncludingFCOISComparator = PAFCOISLib.getSellJunkIncludingFCOISComparator()
                _OnShopOpenInternal(sellStolenJunkIncludingFCOISComparator)
            else
                -- check only for FCOIS markings
                local sellFCOISComparator = PAFCOISLib.getSellFCOISComparator()
                _OnShopOpenInternal(sellFCOISComparator)
            end
        else
            -- either FCOIS or PAIntegration is NOT running, or not setting is turned on; take the default logic
            PAJ.debugln("OnShopOpen withOUT PAIntegration and FCOIS")
            if autoSellJunk then
                -- store current amount of money
                local moneyBefore = GetCurrentMoney()
                local itemCountInBagBefore = GetNumBagUsedSlots(BAG_BACKPACK)
                -- Sell all Companions items (companion items cannot be marked as junk; independent of other junk)
                local soldCompanionCount = SellCompanionItems()
                -- check if there is junk to sell (exclude stolen items = true)
                local hasJunk = HasAnyJunk(BAG_BACKPACK, true)
                if hasJunk then
                    -- Sell all items marked as junk
                    SellAllJunk()
                end
                if hasJunk or soldCompanionCount > 0 then
                    -- after selling, give feedback about the changes
                    _giveDelayedDiffSoldItemsFeedback(moneyBefore, itemCountInBagBefore)
                else
                    -- if there is nothing to sell, immediately fire the callback event for PARepair (if PARepair is enabled)
                    if PA.Repair then
                        PAEM.FireCallbacks(PA.Repair.AddonName, EVENT_OPEN_STORE, "OpenStore")
                    end
                end
            end
        end
    end
end

local function OnStoreAndFenceClose()
    PA.WindowStates.isFenceClosed = true
    PA.WindowStates.isStoreClosed = true
end

local function OnMailboxOpen()
    PA.WindowStates.isMailboxClosed = false
end

local function OnMailboxClose()
    PA.WindowStates.isMailboxClosed = true
end

local function OnTransmuteStationSceneChange(oldState, newState)
    if(newState == SCENE_SHOWN) then
        PA.WindowStates.isTransmuteStationClosed = false
    else
        PA.WindowStates.isTransmuteStationClosed = true
    end
end

local function OnInventorySingleSlotUpdate(eventCode, bagId, slotIndex, isNewItem, itemSoundCategory, inventoryUpdateReason, stackCountChange)
    if bagId ~= BAG_BACKPACK then return end
    if PAJProfileManager.hasActiveProfile() then
        PAJ.debugln("OnInventorySingleSlotUpdate eventCode=%s, bagId=%d, slotIndex=%d, isNewItem=%s, inventoryUpdateReason=%s, stackCountChange=%d", tostring(eventCode), bagId, slotIndex, tostring(isNewItem), tostring(inventoryUpdateReason), stackCountChange)
        -- only proceed it item is not already marked as junk
        local isJunk = IsItemJunk(bagId, slotIndex)
        PAJ.debugln("OnInventorySingleSlotUpdate isJunk=%s", tostring(isJunk))
        if isJunk then return end
        -- then only further proceed, if item is not crafted at not coming from the mailbox (unless the corresponding settings are turned off)
        local PAJunkSavedVars = PAJ.SavedVars
        local itemLink = PAHF.getFormattedItemLink(bagId, slotIndex)
        local isCrafted = IsItemLinkCrafted(itemLink)
		local isReconstructed = IsItemLinkReconstructed(itemLink)

        PAJ.debugln("OnInventorySingleSlotUpdate isCrafted=%s", tostring(isCrafted))
        if (not isCrafted or not PAJunkSavedVars.ignoreCraftedItems) and
                (PA.WindowStates.isMailboxClosed or not PAJunkSavedVars.ignoreMailboxItems) and
                (PA.WindowStates.isTransmuteStationClosed) and not (IsItemLinkSetCollectionPiece(itemLink) and not IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(itemLink))) and not isReconstructed then
            _OnInventorySingleSlotUpdateInternal(bagId, slotIndex, itemLink, isNewItem, stackCountChange)
        end
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Export
PA.Junk = PA.Junk or {}
PA.Junk.OnFenceOpen = OnFenceOpen
PA.Junk.OnShopOpen = OnShopOpen
PA.Junk.OnStoreAndFenceClose = OnStoreAndFenceClose
PA.Junk.OnMailboxOpen = OnMailboxOpen
PA.Junk.OnMailboxClose = OnMailboxClose
PA.Junk.OnTransmuteStationSceneChange = OnTransmuteStationSceneChange
PA.Junk.OnInventorySingleSlotUpdate = OnInventorySingleSlotUpdate
