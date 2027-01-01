
GoldNation = GoldNation or {}

GoldNation.name = "GoldNation"
GoldNation.version = "1.2.5.3"
GoldNation.author = "SvlphvryVoid"
GoldNation.initialized = false
GoldNation.DebugMode = false
GoldNation.savedVariables = nil
-- {Sell, Keep, Discard}
local defaultVariables = {
    GN_AutoLoot = true,
        AL_Gold = true,
        AL_Weapons = true,
        AL_Weapons_Handle = "Sell",
        AL_Armour = true,
        AL_Armour_Handle = "Sell",
        AL_Jewellery = true,
        AL_Jewellery_Handle = "Sell",
        AL_Consumables = true,
        AL_Consumables_Handle = "Sell",
        AL_Collectables = true, -- If we havnt got it, collect it
        AL_Collectables_Handle = "Sell",
        AL_Collectables_Bind = true, -- Bind collectables to account
        AL_Stackables = true,
        AL_OpenContainers = true,

    GN_AutoSell = true,
    GN_AutoRepair = true,
    GN_AutoRecharge = false,
    AR_Threshold = 20,
    GN_SelectedGuildName = "",
    GN_AutoCollect = true,
    GN_LoreBooks = false,
    GN_SkyShards = false,
    GN_OpenSystemMail = false,
    GN_CollectRaffleFunds = false,

    GN_RSTrader = false,
        RS_SellItem = "",
        RS_SellQty = 1,
        RS_SellPrice = 1,

    GN_DebugMode = false,

    DB_Collect = {},
    DB_Sell = {},

}

function GoldNation.DeliverMessage(message, type)
    if type == "error" then
        d("|cFF8C00[G|cE2E209N]: " .. message .. "|r")
    elseif type == "success" then
        d("|cFF8C00[G|cE2E209N]: " .. message .. "|r")
    elseif type == "info" then
        d("|cFF8C00[G|cE2E209N]: " .. message .. "|r")
    else
        d("[GN]: " .. message)
    end
end

-- Check if player is in PVP area (Returns true if in PVP area, false otherwise)
function GoldNation.IsInPVPArea()
    if IsActiveWorldBattleground() then
        return true
    end

    if IsInCampaign() then
        return true
    end

    if IsInCyrodiil() then
        return true
    end

    if IsInImperialCity() then
        return true
    end

    if IsPlayerInAvAWorld() then
        return true
    end

    return false
end
-- ZO_CallLater(function(), 1000)

function GoldNation.Initialize()

    if GoldNation.initialized then
        return
    end

    GoldNation.initialized = true

    savedVariables = ZO_SavedVars:NewAccountWide(
        "GoldNationSavedVariables",
        1,
        nil,
        defaultVariables
    )

    if GoldNation.Automation then
        GoldNation.Automation.Initialize()
    end

    if GoldNation.AutoRecharge then
        GoldNation.AutoRecharge.Initialize()
    end

    if GoldNation.RS_Trader then
        GoldNation.RS_Trader.Initialize()
    end

    if GoldNation.MoneyMaking then
        GoldNation.MoneyMaking.Initialize()
    end

    if GoldNation.Guild then
        GoldNation.Guild.Initialize()
    end

    if GoldNation.Raffle then
        GoldNation.Raffle.Initialize()
    end

    if GoldNation.HandleMail then
        GoldNation.HandleMail.Initialize()
    end

    if GoldNation.Settings then
        GoldNation.Settings.Initialize()
    end

    if GoldNation.LoreBooks then
        GoldNation.LoreBooks.Initialize()
    end

    if GoldNation.SkyShards then
        GoldNation.SkyShards.Initialize()
    end

    if GoldNation.Menu then
        GoldNation.Menu.Initialize()
    end

end

function GoldNation.OnPlayerActivated(event)

    GoldNation.Initialize()

    EVENT_MANAGER:UnregisterForEvent(
        GoldNation.name,
        EVENT_PLAYER_ACTIVATED
    )

end

EVENT_MANAGER:RegisterForEvent(
    GoldNation.name,
    EVENT_PLAYER_ACTIVATED,
    GoldNation.OnPlayerActivated
)

EVENT_MANAGER:RegisterForEvent( -- Register when we take loot
    GoldNation.name,
    EVENT_LOOT_RECEIVED,
    GoldNation.Automation.LootReceived
)

EVENT_MANAGER:RegisterForEvent( -- Register when loot window is closed
    GoldNation.name,
    EVENT_LOOT_CLOSED,
    GoldNation.Automation.LootClosed
)

EVENT_MANAGER:RegisterForEvent( -- Register when a loot window is open
    GoldNation.name,
    EVENT_LOOT_UPDATED,
    GoldNation.Automation.LootUpdated
)

EVENT_MANAGER:RegisterForEvent(
    GoldNation.name,
    EVENT_OPEN_STORE,
    GoldNation.Automation.OpenStore
)

EVENT_MANAGER:RegisterForEvent(
    GoldNation.name,
    EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
    GoldNation.Automation.InventorySingleSlotUpdate
)


SLASH_COMMANDS["/gndebugtest"] = function()
    if GetUnitDisplayName("player") == DecorateDisplayName(GoldNation.author) then
        d("Current Player " .. GetUnitDisplayName("player") .. " and author is " .. GoldNation.author )
    end
   
    local bagSize = GetNumBagUsedSlots(BAG_BACKPACK)
    d("Current Bag Size: " .. bagSize)
            for j = 0, bagSize, 1 do
                local bagItemLink = GetItemLink(BAG_BACKPACK, j)
                local itemtype, specitemtype = GetItemType(BAG_BACKPACK, j)

                d("GoldNation Debug Test: " .. tostring(bagItemLink) .. " (Type: " .. tostring(itemtype) .. ", SpecType: " .. tostring(specitemtype) .. ")")
                
                if itemtype == ITEMTYPE_ARMOR then
                    d("Found an armor item: " .. tostring(bagItemLink))
                end
                    
                    if GetItemLink(BAG_BACKPACK, j) == bagItemLink then
                        --GoldNation.DeliverMessage("Failed to sell -> " .. tostring(bagItemLink) .. " " .. tostring(stack) .. "x (Failed)", "error")
                    else
                        --table.remove(savedVariables.DB_Sell, i)
                        --GoldNation.DeliverMessage("Sold -> " .. tostring(bagItemLink) .. " " .. tostring(stack) .. "x (Sold)", "success")
                    end
                    
            end

end

SLASH_COMMANDS["/gndebugtoggle"] = function()
    savedVariables.GN_DebugMode = not savedVariables.GN_DebugMode
    d("GoldNation Debug Mode is now " .. tostring(savedVariables.GN_DebugMode))
end
-- EVENT_ADD_ON_LOADED
-- EVENT_LOOT_RECEIVED
-- EVENT_LOOT_CLOSED
-- EVENT_LOOT_UPDATED
-- EVENT_OPEN_STORE
-- EVENT_OPEN_FENCE
-- EVENT_LOCKPICK_SUCCESS
-- EVENT_INVENTORY_SINGLE_SLOT_UPDATE
-- 


--local currentScene = SCENE_MANAGER:GetCurrentScene().name
    --if ((IsInGamepadPreferredMode() and tostring(currentScene) == "lootInventoryGamepad") or
    --    (not IsInGamepadPreferredMode() and tostring(currentScene) == "inventory") or false) then
    --    isBagContainer = true
    --end
