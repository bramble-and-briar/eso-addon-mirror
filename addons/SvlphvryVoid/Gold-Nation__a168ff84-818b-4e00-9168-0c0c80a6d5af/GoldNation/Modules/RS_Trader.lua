GoldNation.RS_Trader = {}

ZO_CreateStringId("SI_GOLDNATION_RS_TRADER_SET_ITEM", "Set as RS Trader item")
local SET_RS_TRADER_ITEM_ACTION = SI_GOLDNATION_RS_TRADER_SET_ITEM

local inventoryQuantities = {}
local inventoryRefreshed = false
local autoTrade = nil
local EVENT_NAMESPACE = "GoldNationRS_Trader"
local ANNOUNCEMENT_INTERVAL_MS = 30000

local function IsTradeableSlot(bagId, slotIndex)
    return not IsItemBound(bagId, slotIndex)
        and not IsItemStolen(bagId, slotIndex)
        and not IsItemPlayerLocked(bagId, slotIndex)
        and not IsItemBoPAndTradeable(bagId, slotIndex)
end

function GoldNation.RS_Trader.RefreshInventory()
    local quantities = {}
    local itemNames = {}

    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemLink = GetItemLink(BAG_BACKPACK, slotIndex)
        if itemLink and itemLink ~= "" and IsTradeableSlot(BAG_BACKPACK, slotIndex) then
            local itemName = GetItemLinkName(itemLink)
            if itemName and itemName ~= "" then
                if not quantities[itemName] then
                    quantities[itemName] = 0
                    itemNames[#itemNames + 1] = itemName
                end

                quantities[itemName] = quantities[itemName] + GetSlotStackSize(BAG_BACKPACK, slotIndex)
            end
        end
    end

    table.sort(itemNames)
    inventoryQuantities = quantities
    inventoryRefreshed = true

    return itemNames
end

function GoldNation.RS_Trader.HasInventoryItems()
    return inventoryRefreshed and next(inventoryQuantities) ~= nil
end

function GoldNation.RS_Trader.GetItemQuantity(itemName)
    return inventoryQuantities[itemName] or 0
end

function GoldNation.RS_Trader.SetSellItemFromInventory(bagId, slotIndex, expectedItemLink)
    if not savedVariables or bagId ~= BAG_BACKPACK or not slotIndex then
        GoldNation.DeliverMessage("Could not select that inventory item for RS Trader.", "error")
        return false
    end

    local itemLink = GetItemLink(bagId, slotIndex)
    if not itemLink or itemLink == "" or itemLink ~= expectedItemLink
        or not IsTradeableSlot(bagId, slotIndex) then
        GoldNation.DeliverMessage("That item is no longer available or tradeable.", "error")
        return false
    end

    local itemName = GetItemLinkName(itemLink)
    if not itemName or itemName == "" then
        GoldNation.DeliverMessage("Could not read the selected inventory item.", "error")
        return false
    end

    local itemNames = GoldNation.RS_Trader.RefreshInventory()
    local availableQuantity = GoldNation.RS_Trader.GetItemQuantity(itemName)
    if availableQuantity < 1 then
        GoldNation.DeliverMessage("The selected item is no longer available to trade.", "error")
        return false
    end

    savedVariables.RS_SellItem = itemName
    local quantity = math.floor(tonumber(savedVariables.RS_SellQty) or 1)
    savedVariables.RS_SellQty = math.max(1, math.min(quantity, availableQuantity))

    if GoldNation.Menu and GoldNation.Menu.RefreshRSTraderControls then
        zo_callLater(function()
            GoldNation.Menu.RefreshRSTraderControls(itemNames)
        end, 0)
    end

    GoldNation.DeliverMessage(
        string.format("RS Trader item set to %s (%d tradeable).", itemName, availableQuantity),
        "success"
    )
    return true
end

local function AddSetTraderItemAction(slotActions, inventorySlot)
    if not slotActions or not inventorySlot or slotActions.goldNationRSItemActionAdded then
        return
    end

    local slotType = ZO_InventorySlot_GetType(inventorySlot)
    if slotType ~= SLOT_TYPE_ITEM and slotType ~= SLOT_TYPE_GAMEPAD_INVENTORY_ITEM then
        return
    end

    local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
    if bagId ~= BAG_BACKPACK or not slotIndex or not IsTradeableSlot(bagId, slotIndex) then
        return
    end

    local itemLink = GetItemLink(bagId, slotIndex)
    if not itemLink or itemLink == "" then
        return
    end

    slotActions.goldNationRSItemActionAdded = true
    local function IsStillTradeable()
        return GetItemLink(bagId, slotIndex) == itemLink
            and IsTradeableSlot(bagId, slotIndex)
    end

    slotActions:AddSlotAction(
        SET_RS_TRADER_ITEM_ACTION,
        function()
            GoldNation.RS_Trader.SetSellItemFromInventory(bagId, slotIndex, itemLink)
        end,
        nil,
        IsStillTradeable
    )
end

local function OnInventorySlotActionAdded(slotActions)
    AddSetTraderItemAction(slotActions, slotActions.m_inventorySlot)
end

local function OnInventorySlotActionsCleared(slotActions)
    slotActions.goldNationRSItemActionAdded = nil
end

local function OnGamepadInventoryActionsRefreshing(controller)
    if GAMEPAD_INVENTORY and controller == GAMEPAD_INVENTORY.itemActions then
        AddSetTraderItemAction(controller.slotActions, controller.inventorySlot)
    end
    return false
end

local function CallGameAction(functionName, ...)
    if IsProtectedFunction(functionName) then
        CallSecureProtected(functionName, ...)
    else
        _G[functionName](...)
    end
end

local function GetTradeableStacks(itemName)
    local stacks = {}
    local totalQuantity = 0

    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemLink = GetItemLink(BAG_BACKPACK, slotIndex)
        if itemLink and itemLink ~= "" and IsTradeableSlot(BAG_BACKPACK, slotIndex)
            and GetItemLinkName(itemLink) == itemName then
            local stackCount = GetSlotStackSize(BAG_BACKPACK, slotIndex)
            if stackCount > 0 then
                stacks[#stacks + 1] = {
                    slotIndex = slotIndex,
                    stackCount = stackCount,
                }
                totalQuantity = totalQuantity + stackCount
            end
        end
    end

    return stacks, totalQuantity
end

local function FormatSellAmount(amount)
    if amount < 1000 then
        return tostring(amount)
    end

    local divisor = 1000
    local suffix = "k"
    if amount >= 1000000 then
        divisor = 1000000
        suffix = "m"
    end

    local abbreviatedAmount = math.floor(amount / divisor * 10 + 0.5) / 10
    if suffix == "k" and abbreviatedAmount >= 1000 then
        divisor = 1000000
        suffix = "m"
        abbreviatedAmount = math.floor(amount / divisor * 10 + 0.5) / 10
    end

    local formattedAmount = string.format("%.1f", abbreviatedAmount):gsub("%.0$", "")
    return formattedAmount .. suffix
end

local function GetColoredItemLink(itemLink)
    return GoldNation.Automation.ItemQualityToRGB(GetItemLinkQuality(itemLink), itemLink)
end

local function AnnounceSaleListing()
    if savedVariables and savedVariables.RS_Vocals and savedVariables.GN_RSTrader then
        local itemName = savedVariables.RS_SellItem
        local quantity = math.floor(tonumber(savedVariables.RS_SellQty) or 0)
        local sellAmount = tonumber(savedVariables.RS_SellPrice)

        if itemName and itemName ~= "" and quantity > 0 and sellAmount and sellAmount >= 0 then
            sellAmount = math.floor(sellAmount)
            local stacks, availableQuantity = GetTradeableStacks(itemName)
            if availableQuantity >= quantity and stacks[1] then
                local itemLink = GetItemLink(BAG_BACKPACK, stacks[1].slotIndex)
                if itemLink and itemLink ~= "" then
                    local coloredItemLink = GetColoredItemLink(itemLink)
                    d(
                        string.format(
                            "Selling %d %s for %s",
                            quantity,
                            coloredItemLink,
                            FormatSellAmount(sellAmount)
                        )
                    )
                end
            end
        end
    end

    zo_callLater(AnnounceSaleListing, ANNOUNCEMENT_INTERVAL_MS)
end

local function FindFreeBackpackSlot()
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemLink = GetItemLink(BAG_BACKPACK, slotIndex)
        if not itemLink or itemLink == "" then
            return slotIndex
        end
    end
end

local function BuildOfferPlan(itemName, quantity)
    if not itemName or itemName == "" then
        return nil, "Select an inventory item before enabling RS Trader."
    end

    if not quantity or quantity < 1 or quantity ~= math.floor(quantity) then
        return nil, "The RS Trader sell quantity must be a positive whole number."
    end

    local stacks, totalQuantity = GetTradeableStacks(itemName)
    if totalQuantity < quantity then
        return nil, "The selected tradeable item quantity is no longer available."
    end

    local plan = {}
    local remaining = quantity
    for _, stack in ipairs(stacks) do
        local quantityToOffer = math.min(stack.stackCount, remaining)
        plan[#plan + 1] = {
            slotIndex = stack.slotIndex,
            sourceStackCount = stack.stackCount,
            quantity = quantityToOffer,
        }
        remaining = remaining - quantityToOffer
        if remaining == 0 then
            break
        end
    end

    if #plan > TRADE_NUM_SLOTS then
        return nil, "The selected quantity needs more trade slots than ESO allows."
    end

    for _, plannedStack in ipairs(plan) do
        if plannedStack.quantity < plannedStack.sourceStackCount then
            if not FindFreeBackpackSlot() then
                return nil, "A free backpack slot is required to split the selected stack."
            end
            break
        end
    end

    return plan
end

local AbortAutoTrade
local EvaluateOwnOffer
local EvaluatePayment

local function InspectOwnOffer(trade)
    local totalQuantity = 0
    local itemCount = 0

    for tradeIndex = 1, TRADE_NUM_SLOTS do
        local listedName, _, stackCount = GetTradeItemInfo(TRADE_ME, tradeIndex)
        if stackCount and stackCount > 0 then
            local itemLink = GetTradeItemLink(TRADE_ME, tradeIndex)
            local itemName = itemLink and itemLink ~= "" and GetItemLinkName(itemLink) or listedName
            if itemName ~= trade.itemName then
                return totalQuantity, itemCount, false
            end

            totalQuantity = totalQuantity + stackCount
            itemCount = itemCount + 1
        end
    end

    return totalQuantity, itemCount, true
end

AbortAutoTrade = function(message, cancelTrade)
    if not autoTrade then
        return
    end

    autoTrade = nil
    if message then
        GoldNation.DeliverMessage(message, "error")
    end
    if cancelTrade then
        CallGameAction("TradeCancel")
    end
end

EvaluatePayment = function()
    local trade = autoTrade
    if not trade or trade.phase ~= "waiting_for_gold" then
        return
    end

    if not savedVariables.GN_RSTrader then
        AbortAutoTrade("RS Trader was disabled before the trade completed.", true)
        return
    end

    local offeredQuantity, offeredItemCount, validOffer = InspectOwnOffer(trade)
    if not validOffer or offeredQuantity ~= trade.quantity or offeredItemCount ~= trade.expectedItemCount then
        AbortAutoTrade("The offered item or quantity changed; cancelling the trade.", true)
        return
    end

    local offeredGold = GetTradeMoneyOffer(TRADE_THEM)
    if offeredGold ~= trade.expectedGold then
        if trade.acceptRequested then
            trade.acceptRequested = false
            CallGameAction("TradeEdit")
        end
        return
    end

    if not trade.acceptRequested then
        trade.acceptRequested = true
        CallGameAction("TradeAccept")
    end
end

EvaluateOwnOffer = function()
    local trade = autoTrade
    if not trade or trade.phase ~= "offering" or trade.pendingSplit then
        return
    end

    local offeredQuantity, offeredItemCount, validOffer = InspectOwnOffer(trade)
    if not validOffer or offeredQuantity > trade.quantity or offeredItemCount > trade.expectedItemCount then
        AbortAutoTrade("The requested item could not be offered exactly; cancelling the trade.", true)
        return
    end

    if offeredQuantity == trade.quantity and offeredItemCount == trade.expectedItemCount then
        trade.phase = "waiting_for_gold"
        EvaluatePayment()
    end
end

local function CompletePendingSplit()
    local trade = autoTrade
    local pendingSplit = trade and trade.pendingSplit
    if not pendingSplit then
        return false
    end

    local itemLink = GetItemLink(BAG_BACKPACK, pendingSplit.destinationSlot)
    if not itemLink or itemLink == "" then
        return false
    end

    if GetItemLinkName(itemLink) ~= trade.itemName
        or GetSlotStackSize(BAG_BACKPACK, pendingSplit.destinationSlot) ~= pendingSplit.quantity
        or not IsTradeableSlot(BAG_BACKPACK, pendingSplit.destinationSlot) then
        AbortAutoTrade("The selected item stack could not be split safely; cancelling the trade.", true)
        return true
    end

    trade.pendingSplit = nil
    CallGameAction("TradeAddItem", BAG_BACKPACK, pendingSplit.destinationSlot, pendingSplit.tradeIndex)
    EvaluateOwnOffer()
    return true
end

local function AddOfferPlan(trade)
    trade.phase = "offering"
    trade.expectedItemCount = #trade.plan

    for tradeIndex, plannedStack in ipairs(trade.plan) do
        local itemLink = GetItemLink(BAG_BACKPACK, plannedStack.slotIndex)
        if not itemLink or itemLink == ""
            or GetItemLinkName(itemLink) ~= trade.itemName
            or not IsTradeableSlot(BAG_BACKPACK, plannedStack.slotIndex) then
            AbortAutoTrade("The selected item changed before it could be offered.", true)
            return
        end

        local currentStackCount = GetSlotStackSize(BAG_BACKPACK, plannedStack.slotIndex)
        if currentStackCount ~= plannedStack.sourceStackCount then
            AbortAutoTrade("The selected item quantity changed before it could be offered.", true)
            return
        end

        if plannedStack.quantity == plannedStack.sourceStackCount then
            CallGameAction("TradeAddItem", BAG_BACKPACK, plannedStack.slotIndex, tradeIndex)
        else
            local destinationSlot = FindFreeBackpackSlot()
            if not destinationSlot then
                AbortAutoTrade("A free backpack slot is required to split the selected stack.", true)
                return
            end

            local pendingSplit = {
                destinationSlot = destinationSlot,
                quantity = plannedStack.quantity,
                sourceSlot = plannedStack.slotIndex,
                tradeIndex = tradeIndex,
            }
            trade.pendingSplit = pendingSplit
            CallGameAction(
                "RequestMoveItem",
                BAG_BACKPACK,
                plannedStack.slotIndex,
                BAG_BACKPACK,
                destinationSlot,
                plannedStack.quantity
            )
            CompletePendingSplit()
        end
    end

    EvaluateOwnOffer()
    zo_callLater(function()
        if autoTrade == trade and trade.phase == "offering" then
            EvaluateOwnOffer()
            if autoTrade == trade and trade.phase == "offering" then
                AbortAutoTrade("Timed out while adding the selected item to the trade.", true)
            end
        end
    end, 5000)
end

local function BeginAutoTrade(trade)
    if autoTrade ~= trade or trade.phase ~= "waiting_for_trade" then
        return
    end

    if not savedVariables.GN_RSTrader then
        AbortAutoTrade("RS Trader was disabled before the trade started.", true)
        return
    end

    if not TRADE_WINDOW:IsTrading() then
        AbortAutoTrade("The trade window did not open; cancelling the trade.", true)
        return
    end

    local plan, reason = BuildOfferPlan(trade.itemName, trade.quantity)
    if not plan then
        AbortAutoTrade(reason, true)
        return
    end

    trade.plan = plan
    AddOfferPlan(trade)
end

local function TryBeginAutoTrade(trade, attemptsRemaining)
    if autoTrade ~= trade or trade.phase ~= "waiting_for_trade" then
        return
    end

    if TRADE_WINDOW:IsTrading() then
        BeginAutoTrade(trade)
    elseif attemptsRemaining > 0 then
        zo_callLater(function()
            TryBeginAutoTrade(trade, attemptsRemaining - 1)
        end, 100)
    else
        AbortAutoTrade("The trade window did not open; cancelling the trade.", true)
    end
end

local function IsPlayerInMenu()
    local currentScene = SCENE_MANAGER:GetCurrentScene()
    return SCENE_MANAGER:IsInUIMode()
        or (currentScene and currentScene:GetName() == "gameMenuInGame")
end

local function OnTradeInviteConsidering()
    if autoTrade or not savedVariables or not savedVariables.GN_RSTrader
        or IsPlayerInMenu() or IsLooting() then
        return
    end

    local itemName = savedVariables.RS_SellItem
    local quantity = math.floor(tonumber(savedVariables.RS_SellQty) or 0)
    local expectedGold = tonumber(savedVariables.RS_SellPrice)
    if not expectedGold or expectedGold < 0 then
        GoldNation.DeliverMessage("Set a valid RS Trader gold price before accepting a trade.", "error")
        return
    end

    local plan, reason = BuildOfferPlan(itemName, quantity)
    if not plan then
        GoldNation.DeliverMessage(reason, "error")
        return
    end

    autoTrade = {
        phase = "waiting_for_trade",
        itemName = itemName,
        itemLink = GetItemLink(BAG_BACKPACK, plan[1].slotIndex),
        quantity = quantity,
        expectedGold = math.floor(expectedGold),
    }
    CallGameAction("TradeInviteAccept")
end

local function OnTradeInviteAccepted()
    if autoTrade and autoTrade.phase == "waiting_for_trade" then
        TryBeginAutoTrade(autoTrade, 20)
    end
end

local function OnTradeItemChanged(_, who)
    if not autoTrade or who ~= TRADE_ME then
        return
    end

    if autoTrade.phase == "offering" then
        EvaluateOwnOffer()
    elseif autoTrade.phase == "waiting_for_gold" then
        EvaluatePayment()
    end
end

local function OnTradeMoneyChanged(_, who)
    if who == TRADE_THEM then
        EvaluatePayment()
    end
end

local function OnTradeConfirmationChanged(_, who, level)
    if autoTrade and who == TRADE_ME then
        autoTrade.acceptRequested = level ~= TRADE_CONFIRM_EDIT
        EvaluatePayment()
    end
end

local function OnInventorySlotUpdated(_, bagId, slotIndex)
    if autoTrade and autoTrade.pendingSplit
        and bagId == BAG_BACKPACK and slotIndex == autoTrade.pendingSplit.destinationSlot then
        CompletePendingSplit()
    end
end

local function OnTradeCanceled()
    autoTrade = nil
end

local function OnTradeFailed()
    if autoTrade then
        autoTrade = nil
        GoldNation.DeliverMessage("The RS Trader transaction failed.", "error")
    end
end

local function OnTradeSucceeded()
    if autoTrade then
        local completedTrade = autoTrade
        autoTrade = nil
        GoldNation.DeliverMessage("RS Trader sale completed.", "success")

        local requiredQuantity = math.floor(
            tonumber(savedVariables.RS_SellQty) or completedTrade.quantity
        )
        local _, remainingQuantity = GetTradeableStacks(completedTrade.itemName)
        if remainingQuantity < requiredQuantity then
            if remainingQuantity == 0 and savedVariables.RS_Vocals then
                d(string.format(
                    "All %ss have been sold",
                    GetColoredItemLink(completedTrade.itemLink)
                ))
            end
            savedVariables.GN_RSTrader = false
        end
    end
end

function GoldNation.RS_Trader.Initialize()
    zo_callLater(AnnounceSaleListing, ANNOUNCEMENT_INTERVAL_MS)

    SecurePostHook(ZO_InventorySlotActions, "AddSlotAction", OnInventorySlotActionAdded)
    SecurePostHook(ZO_InventorySlotActions, "Clear", OnInventorySlotActionsCleared)
    if ZO_ItemSlotActionsController then
        ZO_PreHook(
            ZO_ItemSlotActionsController,
            "RefreshKeybindStrip",
            OnGamepadInventoryActionsRefreshing
        )
    end

    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_INVITE_CONSIDERING, OnTradeInviteConsidering)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_INVITE_ACCEPTED, OnTradeInviteAccepted)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_INVITE_CANCELED, OnTradeCanceled)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_INVITE_DECLINED, OnTradeCanceled)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_ITEM_ADDED, OnTradeItemChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_ITEM_REMOVED, OnTradeItemChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_ITEM_UPDATED, OnTradeItemChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_MONEY_CHANGED, OnTradeMoneyChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_CONFIRMATION_CHANGED, OnTradeConfirmationChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_CANCELED, OnTradeCanceled)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_FAILED, OnTradeFailed)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TRADE_SUCCEEDED, OnTradeSucceeded)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdated)
end
