-- Addon: ShowLootChat
-- Version: 1.0
-- Created by P A G O O K

local function LootErhalten(eventCode, receivedBy, itemName, lootAnzahl, itemSound, lootType, self)
    if not self then return end
    local anzahl = ""
    if lootAnzahl > 1 then
        anzahl = string.format("|cFFFF00 x%d", lootAnzahl)
    end
    df("|cFFFF00You loot:|r %s%s", "|cFFFFFF[" .. itemName .. "|cFFFFFF]", anzahl)
end

local GoldAlt = 0
local function MoneyUpdate(eventCode, GoldNeu, GoldAlt, reason)
    if reason == CURRENCY_CHANGE_REASON_VENDOR or reason == CURRENCY_CHANGE_REASON_COMMAND then
        return
    end
    local GoldErhalten = GoldNeu - GoldAlt
    if GoldAlt > 0 and GoldErhalten > 0 then
        local goldIcon = " |t16:16:EsoUI/Art/currency/currency_gold.dds|t"
        df("|cFFFF00You loot:|r %s%s", "|cFFFFFF" .. GoldErhalten .. "|cFFFFFF", goldIcon)
    end
    GoldAlt = GoldNeu
end

local function PlayerEinloggen()
	d("ShowLootChat are |c2dc50eACTIVATED")
	EVENT_MANAGER:UnregisterForEvent("ShowLootChat", EVENT_PLAYER_ACTIVATED, PlayerEinloggen)
end

function OnAddOnLoaded(eventCode, addOnName)
    if addOnName ~= "ShowLootChat" then return end
    GoldAlt = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
    EVENT_MANAGER:RegisterForEvent("ShowLootChat", EVENT_LOOT_RECEIVED, LootErhalten)
    EVENT_MANAGER:RegisterForEvent("ShowLootChat", EVENT_MONEY_UPDATE, MoneyUpdate)
    EVENT_MANAGER:UnregisterForEvent("ShowLootChat", EVENT_ADD_ON_LOADED)
end
EVENT_MANAGER:RegisterForEvent("ShowLootChat", EVENT_ADD_ON_LOADED, OnAddOnLoaded)
EVENT_MANAGER:RegisterForEvent("ShowLootChat", EVENT_PLAYER_ACTIVATED, PlayerEinloggen)