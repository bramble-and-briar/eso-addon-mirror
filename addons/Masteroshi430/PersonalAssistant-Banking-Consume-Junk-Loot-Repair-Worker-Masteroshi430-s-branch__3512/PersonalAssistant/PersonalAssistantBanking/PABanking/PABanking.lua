-- Local instances of Global tables --
local PA = PersonalAssistant
local PAB = PA.Banking
local PABProfileManager = PA.ProfileManager.PABanking
local PAEM = PA.EventManager

-- ---------------------------------------------------------------------------------------------------------------------

-- NOTE: Filling up existing stacks can be done immediately; creating new stacks takes time (i.e. delay required)

-- ---------------------------------------------------------------------------------------------------------------------

local function _finishBankingItemTransfer()
    PAB.debugln("==============================================================")
    PAB.debugln("PA.Banking._finishBankingItemTransfer (7)")
    PAB.isBankItemTransferBlocked = false
    -- update the icons
    if PA.Loot and PA.ProfileManager.PALoot.hasActiveProfile() then
        PA.Loot.ItemIcons.refreshScrollListVisible()
    end
    -- update/hide the Keybind Strip
    PAB.KeybindStrip.updateBankKeybindStrip()
    -- inform player that everything is done
    PAB.println(SI_PA_CHAT_BANKING_FINISHED)

    local passedGameTime = GetGameTimeMilliseconds() - PAB.startGameTime
    PAB.debugln('PABanking:executeBankingItemTransfers took approx. %f s', PA.HelperFunctions.round(passedGameTime / 1000, 1))
end

local function _printLWCMessageIfItemsSkipped()
    PAB.debugln("==============================================================")
    PAB.debugln("PA.Banking._printLWCMessageIfItemsSkipped (6)")
    if PAB.hasSomeItemskippedForLWC then
        -- if some items were skipped because of LWC; display a message
        PAB.println(SI_PA_CHAT_BANKING_ITEMS_SKIPPED_LWC)
    end
    -- Execute the function queue
    PAEM.executeNextFunctionInQueue(PAB.AddonName)
end

local function _stackBags()
    PAB.debugln("==============================================================")
    PAB.debugln("PA.Banking._stackBags (0 / 5)")
	
    if PAB.SavedVars.autoStackBags then
        StackBag(PAB.currentBankBag)
		
        -- if IsESOPlusSubscriber() then
            -- StackBag(BAG_SUBSCRIBER_BANK)
        -- end
		
        StackBag(BAG_BACKPACK)
		
		PAB.SavedVars.LastStackBags = GetTimeStamp()
    end
    -- Execute the function queue
    PAEM.executeNextFunctionInQueue(PAB.AddonName)
end

-- OPTIMIZE: rename to specify that this triggers the compatibility?
local function hasLazyWritCrafterAndShouldGrabEnabled()
    if WritCreater and PA.Integration and PA.ProfileManager.PAIntegration.hasActiveProfile() then
        local _, hasAny = WritCreater.writSearch()
        return hasAny and WritCreater:GetSettings().shouldGrab and PA.Integration.SavedVars.LazyWritCrafter.compatibility
    end
    return false
end

local function executeBankingItemTransfers()
    -- only one transfer run at a time (bank, house chest and furnishing vault)
    if PAB.isBankItemTransferBlocked then
        PAB.debugln("PAB.isBankItemTransferBlocked = TRUE - parallel execution BLOCKED")
        return
    end
    -- block other item transfers (unblocked by _finishBankingItemTransfer or when the bank is closed)
    PAB.isBankItemTransferBlocked = true
    -- update/hide the Keybind Strip
    PAB.KeybindStrip.updateBankKeybindStrip()

    PAB.startGameTime = GetGameTimeMilliseconds()
    
    if IsFurnitureVault(PAB.currentBankBag) and IsESOPlusSubscriber() and PAB.SavedVars.Advanced.FurnitureVaultDump then --Furnishing Vault
       SHARED_INVENTORY:RefreshInventory(BAG_BACKPACK)
       SHARED_INVENTORY:RefreshInventory(PAB.currentBankBag)
       local passedGameTime = GetGameTimeMilliseconds() - PAB.startGameTime
       PAB.debugln('SHARED_INVENTORY:RefreshInventory took approx. %d ms', passedGameTime)
       
      PAEM.addFunctionToQueue(_finishBankingItemTransfer, PAB.AddonName) -- unblock item transfers again at the end
      PAEM.addFunctionToQueue(_stackBags, PAB.AddonName)
      PAEM.addFunctionToQueue(PAB.FurnitureVaultDump, PAB.AddonName, 100)
      PAEM.addFunctionToQueue(_stackBags, PAB.AddonName)
      
      -- Execute the function queue
      PAEM.executeNextFunctionInQueue(PAB.AddonName)
       
    elseif IsHouseBankBag(PAB.currentBankBag) then -- house chest
      SHARED_INVENTORY:RefreshInventory(BAG_BACKPACK)
      SHARED_INVENTORY:RefreshInventory(PAB.currentBankBag)
      if IsESOPlusSubscriber() then
        SHARED_INVENTORY:RefreshInventory(BAG_SUBSCRIBER_BANK)
      end
      local passedGameTime = GetGameTimeMilliseconds() - PAB.startGameTime
      PAB.debugln('SHARED_INVENTORY:RefreshInventory took approx. %d ms', passedGameTime)
      
      PAEM.addFunctionToQueue(_finishBankingItemTransfer, PAB.AddonName) -- unblock item transfers again at the end
      PAEM.addFunctionToQueue(_stackBags, PAB.AddonName)
      PAEM.addFunctionToQueue(PAB.depositOrWithdrawCustomItems, PAB.AddonName, 100)
      PAEM.addFunctionToQueue(_stackBags, PAB.AddonName)
      
      -- Execute the function queue
      PAEM.executeNextFunctionInQueue(PAB.AddonName)
      
    else -- regular bank
            -- before queueing up the transactions, ensure that the SHARED_INVENTORY is updated
          SHARED_INVENTORY:RefreshInventory(BAG_BACKPACK)
          SHARED_INVENTORY:RefreshInventory(BAG_BANK)
          if IsESOPlusSubscriber() then
            SHARED_INVENTORY:RefreshInventory(BAG_SUBSCRIBER_BANK)
          end
          local passedGameTime = GetGameTimeMilliseconds() - PAB.startGameTime
          PAB.debugln('SHARED_INVENTORY:RefreshInventory took approx. %d ms', passedGameTime)

          -- add the different item transactions to the function queue (will be executed in REVERSE order)
          -- the eligibility is checked within the transactions
          -- give it 100ms time to "refresh" the bag data structure after stacking
          PAEM.addFunctionToQueue(_finishBankingItemTransfer, PAB.AddonName) -- unblock item transfers again at the end
          PAEM.addFunctionToQueue(_printLWCMessageIfItemsSkipped, PAB.AddonName)
          PAEM.addFunctionToQueue(_stackBags, PAB.AddonName)
          PAEM.addFunctionToQueue(PAB.depositOrWithdrawCustomItems, PAB.AddonName, 100)
          PAEM.addFunctionToQueue(PAB.depositOrWithdrawFCOISMarkedItems, PAB.AddonName, 100)
          PAEM.addFunctionToQueue(PAB.depositOrWithdrawAvAItems, PAB.AddonName, 100)
          PAEM.addFunctionToQueue(PAB.depositOrWithdrawAdvancedItems, PAB.AddonName, 100)
          PAEM.addFunctionToQueue(PAB.depositOrWithdrawCraftingItems, PAB.AddonName, 100)
          PAEM.addFunctionToQueue(_stackBags, PAB.AddonName)

          -- Execute the function queue
          PAEM.executeNextFunctionInQueue(PAB.AddonName)

    end
end


local function OnBankOpen(eventCode, bankBag)
    -- anti spam
	PAB.SavedVars.LastOnBankOpen = PAB.SavedVars.LastOnBankOpen or 0
	if GetTimeStamp() <= PAB.SavedVars.LastOnBankOpen + 1 then
	   return
	end 
	
	PAB.currentBankBag = bankBag
	
   if PABProfileManager.hasActiveProfile() then
        -- set the global variable to 'false'
        PA.WindowStates.isBankClosed = false

        -- start with that no items were skipped for LazyWritCrafter
        PAB.hasSomeItemskippedForLWC = false

        -- show the keybindings when accessing bank view
        PAB.KeybindStrip.onBankOpenShowKeybindStrip()

        -- trigger the deposit and withdrawal of gold
        if not PAB.isBankCurrencyTransferBlocked and not IsHouseBankBag(bankBag) then
            -- block others currency transfers
            PAB.isBankCurrencyTransferBlocked = true
            -- trigger currency transfer (includes unblocking)
            PAB.depositOrWithdrawCurrencies()
        end

        -- only directly execute all item transfers when setting is on
        if PAB.SavedVars.autoExecuteItemTransfers then
            executeBankingItemTransfers()
        else
            PAB.debugln("autoExecuteItemTransfers DISABLED - all item transfers skipped")
        end
    end

    -- some debug statements
    if PA.debug then
        PAB.debugln("IsESOPlusSubscriber() = %s", tostring(IsESOPlusSubscriber()));
        PAB.debugln("HasCraftBagAccess() = %s", tostring(HasCraftBagAccess()));
        PAB.debugln("GetBagUseableSize(BAG_BACKPACK) = %d   |   [%d used, %d free]", GetBagUseableSize(BAG_BACKPACK), GetNumBagUsedSlots(BAG_BACKPACK), GetNumBagFreeSlots(BAG_BACKPACK));
        PAB.debugln("GetBagUseableSize(BAG_BANK) = %d   |   [%d used, %d free]", GetBagUseableSize(BAG_BANK), GetNumBagUsedSlots(BAG_BANK), GetNumBagFreeSlots(BAG_BANK));
        PAB.debugln("GetBagUseableSize(BAG_GUILDBANK) = %d   |   [%d used, %d free]", GetBagUseableSize(BAG_GUILDBANK), GetNumBagUsedSlots(BAG_GUILDBANK), GetNumBagFreeSlots(BAG_GUILDBANK));
        PAB.debugln("GetBagUseableSize(BAG_SUBSCRIBER_BANK) = %d   |   [%d used, %d free]", GetBagUseableSize(BAG_SUBSCRIBER_BANK), GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK), GetNumBagFreeSlots(BAG_SUBSCRIBER_BANK));
        PAB.debugln("GetBagUseableSize(BAG_VIRTUAL) = %d   |   [%d used, %d free]", GetBagUseableSize(BAG_VIRTUAL), GetNumBagUsedSlots(BAG_VIRTUAL), GetNumBagFreeSlots(BAG_VIRTUAL));
        PAB.debugln("GetNextVirtualBagSlotId() = %d", GetNextVirtualBagSlotId() or -1);
        PAB.debugln("IsHouseBankBag() = %s", tostring(IsHouseBankBag(bankBag)));
    end
	
	PAB.SavedVars.LastOnBankOpen = GetTimeStamp()  
end

local function OnBankClose()
    -- hide the keybindings when leaving bank view
    PAB.KeybindStrip.onBankCloseHideKeybindStrip()

    -- unblock the item and currency transfer when leaving the bank
    PAB.isBankCurrencyTransferBlocked = false
    PAB.isBankItemTransferBlocked = false

    -- set the global variable to 'true' so the bankClosing can be detected
    PA.WindowStates.isBankClosed = true
	
	PAB.currentBankBag = nil
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Export
PA.Banking = PA.Banking or {}
PA.Banking.hasLazyWritCrafterAndShouldGrabEnabled = hasLazyWritCrafterAndShouldGrabEnabled
PA.Banking.executeBankingItemTransfers = executeBankingItemTransfers
PA.Banking.OnBankOpen = OnBankOpen
PA.Banking.OnBankClose = OnBankClose