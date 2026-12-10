-- KelaPadUI trading history.
-- Centralizes the former standalone KelaPadUIBuyingData and KelaPadUIListingData add-ons.
-- Data is stored in the existing KelaPadUIEnhanced_SV file so no additional SavedVariables are needed.

local KelaPadUI = KelaPadUI

-- The saved buying and listing tables are kept on the shared trading-house table
-- (KelaPadUI.TradingHouse.buyingData and .listingData). This file loads before the
-- shared module, so it creates the table the same way shared does.
KelaPadUI.TradingHouse = KelaPadUI.TradingHouse or {}

local KELA_BUYING_DATA_RETENTION_PERIOD = 30
local KELA_LISTING_DATA_RETENTION_PERIOD = 30
local KELA_ITEMDATA_WITH_COUNTCHANGE = {}

-- Listing results are stored as codes and drawn through KelaPadUI.ListingResultIcons,
-- so a texture path change never invalidates saved history.
local KPUI_LISTING_TRADED = "traded"
local KPUI_LISTING_SOLD = "sold"
local KPUI_LISTING_RECALLED = "recalled"
KelaPadUI.ListingResultIcons =
{
	[KPUI_LISTING_TRADED] = "|t14:14:KelaPadUIEnhanced/kpui_textures/traded.dds|t",
	[KPUI_LISTING_SOLD] = "|t14:14:KelaPadUIEnhanced/kpui_textures/sold.dds|t",
	[KPUI_LISTING_RECALLED] = "|t14:14:KelaPadUIEnhanced/kpui_textures/recalled.dds|t",
}

KelaPadUI.ATTGuildStat = {}

-- Trade categories used by the guild statistics tooltip.
local KELA_TRADE_CATEGORY_MISCELLANEOUS = 1
local KELA_TRADE_CATEGORY_WEAPONS = 2
local KELA_TRADE_CATEGORY_ARMOR = 3
local KELA_TRADE_CATEGORY_JEWELRY = 4
local KELA_TRADE_CATEGORY_ALCHEMY_REAGENTS = 5
local KELA_TRADE_CATEGORY_ALCHEMY_BASE = 6
local KELA_TRADE_CATEGORY_ALCHEMY_POTION = 7
local KELA_TRADE_CATEGORY_ALCHEMY_POISON = 8
local KELA_TRADE_CATEGORY_PROVISIONING_MATERIAL = 9
local KELA_TRADE_CATEGORY_PROVISIONING_DRINK = 10
local KELA_TRADE_CATEGORY_PROVISIONING_FOOD = 11
local KELA_TRADE_CATEGORY_CRAFTING_RAW = 12
local KELA_TRADE_CATEGORY_CRAFTING_MATERIAL = 13
local KELA_TRADE_CATEGORY_CRAFTING_BOOSTER = 14
local KELA_TRADE_CATEGORY_CRAFTING_TRAIT = 15
local KELA_TRADE_CATEGORY_CRAFTING_STYLE_MATERIAL = 16
local KELA_TRADE_CATEGORY_STYLE_MOTIF = 17
local KELA_TRADE_CATEGORY_MASTER_WRIT = 18
local KELA_TRADE_CATEGORY_RECIPES = 19
local KELA_TRADE_CATEGORY_FURNISHING_MATERIAL = 20
local KELA_TRADE_CATEGORY_FURNISHING = 21
local KELA_TRADE_CATEGORY_SIEGES = 22
local KELA_TRADE_CATEGORY_ENCHANTING_RUNE = 23
local KELA_TRADE_CATEGORY_ENCHANTING_GLYPH = 24
local KELA_TRADE_CATEGORY_TOOL = 25
local KELA_TRADE_CATEGORY_LOCKPICK = 26
local KELA_TRADE_CATEGORY_LURE = 27
local KELA_TRADE_CATEGORY_SOUL_GEM = 28
local KELA_TRADE_CATEGORY_FISH = 29
local KELA_TRADE_CATEGORY_TROPHY = 30
local KELA_TRADE_CATEGORY_COLLECTIBLE = 31
local KELA_TRADE_CATEGORY_TREASURE = 32
local KELA_TRADE_CATEGORY_TRASH = 33

local ITEM_TYPE_TO_CATEGORY_MAP = {
	[ITEMTYPE_WEAPON] = KELA_TRADE_CATEGORY_WEAPONS,
	[ITEMTYPE_REAGENT] = KELA_TRADE_CATEGORY_ALCHEMY_REAGENTS,
	[ITEMTYPE_POTION_BASE] = KELA_TRADE_CATEGORY_ALCHEMY_BASE,
	[ITEMTYPE_POISON_BASE] = KELA_TRADE_CATEGORY_ALCHEMY_BASE,
	[ITEMTYPE_POTION] = KELA_TRADE_CATEGORY_ALCHEMY_POTION,
	[ITEMTYPE_POISON] = KELA_TRADE_CATEGORY_ALCHEMY_POISON,
	[ITEMTYPE_INGREDIENT] = KELA_TRADE_CATEGORY_PROVISIONING_MATERIAL,
	[ITEMTYPE_ADDITIVE] = KELA_TRADE_CATEGORY_PROVISIONING_MATERIAL,
	[ITEMTYPE_SPICE] = KELA_TRADE_CATEGORY_PROVISIONING_MATERIAL,
	[ITEMTYPE_FLAVORING] = KELA_TRADE_CATEGORY_PROVISIONING_MATERIAL,
	[ITEMTYPE_DRINK] = KELA_TRADE_CATEGORY_PROVISIONING_DRINK,
	[ITEMTYPE_FOOD] = KELA_TRADE_CATEGORY_PROVISIONING_FOOD,
	[ITEMTYPE_BLACKSMITHING_RAW_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_RAW,
	[ITEMTYPE_CLOTHIER_RAW_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_RAW,
	[ITEMTYPE_WOODWORKING_RAW_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_RAW,
	[ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_RAW,
	[ITEMTYPE_JEWELRYCRAFTING_RAW_BOOSTER] = KELA_TRADE_CATEGORY_CRAFTING_RAW,
	[ITEMTYPE_BLACKSMITHING_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_MATERIAL,
	[ITEMTYPE_CLOTHIER_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_MATERIAL,
	[ITEMTYPE_JEWELRYCRAFTING_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_MATERIAL,
	[ITEMTYPE_WOODWORKING_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_MATERIAL,
	[ITEMTYPE_BLACKSMITHING_BOOSTER] = KELA_TRADE_CATEGORY_CRAFTING_BOOSTER,
	[ITEMTYPE_CLOTHIER_BOOSTER] = KELA_TRADE_CATEGORY_CRAFTING_BOOSTER,
	[ITEMTYPE_JEWELRYCRAFTING_BOOSTER] = KELA_TRADE_CATEGORY_CRAFTING_BOOSTER,
	[ITEMTYPE_WOODWORKING_BOOSTER] = KELA_TRADE_CATEGORY_CRAFTING_BOOSTER,
	[ITEMTYPE_ARMOR_TRAIT] = KELA_TRADE_CATEGORY_CRAFTING_TRAIT,
	[ITEMTYPE_WEAPON_TRAIT] = KELA_TRADE_CATEGORY_CRAFTING_TRAIT,
	[ITEMTYPE_JEWELRY_RAW_TRAIT] = KELA_TRADE_CATEGORY_CRAFTING_TRAIT,
	[ITEMTYPE_JEWELRY_TRAIT] = KELA_TRADE_CATEGORY_CRAFTING_TRAIT,
	[ITEMTYPE_STYLE_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_STYLE_MATERIAL,
	[ITEMTYPE_RAW_MATERIAL] = KELA_TRADE_CATEGORY_CRAFTING_STYLE_MATERIAL,
	[ITEMTYPE_RACIAL_STYLE_MOTIF] = KELA_TRADE_CATEGORY_STYLE_MOTIF,
	[ITEMTYPE_MASTER_WRIT] = KELA_TRADE_CATEGORY_MASTER_WRIT,
	[ITEMTYPE_RECIPE] = KELA_TRADE_CATEGORY_RECIPES,
	[ITEMTYPE_FURNISHING_MATERIAL] = KELA_TRADE_CATEGORY_FURNISHING_MATERIAL,
	[ITEMTYPE_FURNISHING] = KELA_TRADE_CATEGORY_FURNISHING,
	[ITEMTYPE_SIEGE] = KELA_TRADE_CATEGORY_SIEGES,
	[ITEMTYPE_AVA_REPAIR] = KELA_TRADE_CATEGORY_SIEGES,
	[ITEMTYPE_ENCHANTING_RUNE_POTENCY] = KELA_TRADE_CATEGORY_ENCHANTING_RUNE,
	[ITEMTYPE_ENCHANTING_RUNE_ASPECT] = KELA_TRADE_CATEGORY_ENCHANTING_RUNE,
	[ITEMTYPE_ENCHANTING_RUNE_ESSENCE] = KELA_TRADE_CATEGORY_ENCHANTING_RUNE,
	[ITEMTYPE_GLYPH_WEAPON] = KELA_TRADE_CATEGORY_ENCHANTING_GLYPH,
	[ITEMTYPE_GLYPH_ARMOR] = KELA_TRADE_CATEGORY_ENCHANTING_GLYPH,
	[ITEMTYPE_GLYPH_JEWELRY] = KELA_TRADE_CATEGORY_ENCHANTING_GLYPH,
	[ITEMTYPE_TOOL] = KELA_TRADE_CATEGORY_TOOL,
	[ITEMTYPE_GROUP_REPAIR] = KELA_TRADE_CATEGORY_TOOL,
	[ITEMTYPE_LOCKPICK] = KELA_TRADE_CATEGORY_LOCKPICK,
	[ITEMTYPE_LURE] = KELA_TRADE_CATEGORY_LURE,
	[ITEMTYPE_SOUL_GEM] = KELA_TRADE_CATEGORY_SOUL_GEM,
	[ITEMTYPE_FISH] = KELA_TRADE_CATEGORY_FISH,
	[ITEMTYPE_TROPHY] = KELA_TRADE_CATEGORY_TROPHY,
	[ITEMTYPE_COLLECTIBLE] = KELA_TRADE_CATEGORY_COLLECTIBLE,
	[ITEMTYPE_TREASURE] = KELA_TRADE_CATEGORY_TREASURE,
	[ITEMTYPE_TRASH] = KELA_TRADE_CATEGORY_TRASH,
}

local ARMOR_EQUIP_TYPE_TO_CATEGORY_MAP = {
	[EQUIP_TYPE_CHEST] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_FEET] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_HAND] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_HEAD] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_LEGS] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_SHOULDERS] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_WAIST] = KELA_TRADE_CATEGORY_ARMOR,
	[EQUIP_TYPE_NECK] = KELA_TRADE_CATEGORY_JEWELRY,
	[EQUIP_TYPE_RING] = KELA_TRADE_CATEGORY_JEWELRY,
}

function KelaPadUI.GetItemTradeCategory(itemLink)
	if not itemLink then
		return KELA_TRADE_CATEGORY_MISCELLANEOUS
	end

	local itemType = GetItemLinkItemType(itemLink)
	if itemType == ITEMTYPE_ARMOR then
		return ARMOR_EQUIP_TYPE_TO_CATEGORY_MAP[GetItemLinkEquipType(itemLink)] or KELA_TRADE_CATEGORY_ARMOR
	end

	return ITEM_TYPE_TO_CATEGORY_MAP[itemType] or KELA_TRADE_CATEGORY_MISCELLANEOUS
end

local function GetBuyingTable()
	return KelaPadUI.TradingHouse.buyingData and KelaPadUI.TradingHouse.buyingData["buyingTable"]
end

local function GetListingTable()
	return KelaPadUI.TradingHouse.listingData and KelaPadUI.TradingHouse.listingData["listingTable"]
end

function KelaPadUI.AddToBuyingUniqueTable(uniqueId, itemName, buyPrice, buyPricePerUnit, listingIndex, displayQuality)
	local buyingTable = GetBuyingTable()
	if not buyingTable or not uniqueId then
		return
	end

	local itemUID = Id64ToString(uniqueId)
	local guildName = ""
	local currentGuildId = GetSelectedTradingHouseGuildId()
	if currentGuildId then
		guildName = select(2, GetCurrentTradingHouseGuildDetails())
	end

	buyingTable[itemUID] = {
		["buyingTimeStamp"] = GetTimeStamp(),
		["guildName"] = guildName,
		["itemName"] = itemName,
		["displayQuality"] = displayQuality,
		["buyPrice"] = buyPrice,
		["buyPricePerUnit"] = buyPricePerUnit,
	}
end

local function KelaCleanupBuyingHistory()
	local buyingTable = GetBuyingTable()
	if not buyingTable then
		return
	end

	local checkingTimeStamp = GetTimeStamp() - (KELA_BUYING_DATA_RETENTION_PERIOD * ZO_ONE_DAY_IN_SECONDS)
	for itemUID, data in pairs(buyingTable) do
		if type(data) == "table" and (tonumber(data["buyingTimeStamp"]) or 0) < checkingTimeStamp then
			buyingTable[itemUID] = nil
		end
	end
end

local function KelaOnTradingHistoryInventoryChanged(eventCode, bagId, slotIndex, isNewItem, itemSoundCategory, updateReason, stackCountChange)
	local buyingTable = GetBuyingTable()
	if not buyingTable then
		return
	end

	local link = GetItemLink(bagId, slotIndex)
	if link == "" then
		KELA_ITEMDATA_WITH_COUNTCHANGE = {}
		return
	end

	if not isNewItem and stackCountChange and stackCountChange > 0 then
		local uniqueId = GetItemUniqueId(bagId, slotIndex)
		if uniqueId then
			local itemUID = Id64ToString(uniqueId)
			local itemName = GetItemName(bagId, slotIndex)
			for uid, data in pairs(buyingTable) do
				if type(data) == "table" and data["itemName"] == itemName then
					KELA_ITEMDATA_WITH_COUNTCHANGE = {
						["itemUID"] = itemUID,
						["link"] = link,
						["itemName"] = itemName,
					}
					break
				end
			end
		end
	elseif not isNewItem and stackCountChange and stackCountChange < 0 then
		local pendingData = KELA_ITEMDATA_WITH_COUNTCHANGE
		if pendingData["link"] == link and pendingData["itemName"] then
			-- Several purchases can share a name: the most recent one (the lowest id on a tie), so the
			-- choice does not depend on the order pairs() visits the saved table in.
			local best, bestUid
			for uid, data in pairs(buyingTable) do
				if type(data) == "table" and data["itemName"] == pendingData["itemName"] then
					local newer = not best or (data["buyingTimeStamp"] or 0) > (best["buyingTimeStamp"] or 0)
					local tied = best and (data["buyingTimeStamp"] or 0) == (best["buyingTimeStamp"] or 0) and tostring(uid) < tostring(bestUid)
					if newer or tied then
						best, bestUid = data, uid
					end
				end
			end
			if best then
				buyingTable[pendingData["itemUID"]] = KelaPadUI.GetTableCopy(best)
			end
		end
		KELA_ITEMDATA_WITH_COUNTCHANGE = {}
	else
		KELA_ITEMDATA_WITH_COUNTCHANGE = {}
	end
end

function KelaPadUI.AddToListingTable(bagId, listingIndex, stackCount, desiredPrice)
	local listingTable = GetListingTable()
	if not listingTable or not listingIndex then
		return
	end

	local itemLink = GetItemLink(bagId, listingIndex)
	if itemLink == "" then
		return
	end

	local currentGuildId = GetSelectedTradingHouseGuildId()
	local guildName = currentGuildId and GetGuildName(currentGuildId) or ""
	local listingTime = GetTimeStamp()
	while listingTable[listingTime] do
		listingTime = listingTime + 0.001
	end

	listingTable[listingTime] = {
		["itemLink"] = itemLink,
		["stackCount"] = stackCount,
		["guildId"] = currentGuildId,
		["guildName"] = guildName,
		["desiredPrice"] = desiredPrice,
		["result"] = KPUI_LISTING_TRADED,
		["seller"] = GetUnitDisplayName("player"),
	}
end

function KelaPadUI.RemoveFromListingTable(listingIndex, stackCount, desiredPrice, timeRemaining, itemSoldLink, seller, timeSinceEvent, guild)
	local listingTable = GetListingTable()
	if not listingTable then
		return
	end

	local removingTime = timeSinceEvent and (GetTimeStamp() - timeSinceEvent) or GetTimeStamp()
	local itemLink
	local result
	local unknownMustAdd

	if not itemSoldLink then
		if not listingIndex then
			return
		end
		itemLink = GetTradingHouseListingItemLink(listingIndex)
		result = KPUI_LISTING_RECALLED
		unknownMustAdd = true
	else
		itemLink = itemSoldLink
		result = KPUI_LISTING_SOLD
		unknownMustAdd = (GetUnitDisplayName("player") == seller)
	end

	if not itemLink then
		return
	end

	local currentGuildId
	local guildName
	if type(guild) == "string" then
		guildName = guild
		for i = 1, GetNumGuilds() do
			local guildId = GetGuildId(i)
			if GetGuildName(guildId) == guildName then
				currentGuildId = guildId
				break
			end
		end
	else
		currentGuildId = type(guild) == "number" and guild or GetSelectedTradingHouseGuildId()
		if currentGuildId then
			guildName = GetGuildName(currentGuildId)
		end
	end

	if not guildName or guildName == "" then
		return
	end

	-- A recall knows the listing's remaining time; a sale replayed from ATT does
	-- not, so an unmatched sale is recorded at its sale time. A start time 30
	-- days back would be pruned at the next load and re-added on every login.
	local listingTime = timeRemaining and (removingTime - (ZO_ONE_MONTH_IN_SECONDS - timeRemaining)) or removingTime
	local saleTime = itemSoldLink and removingTime or nil
	local removed = false
	local match, matchStartTime
	local stackCountValue = tonumber(stackCount) or stackCount
	local desiredPriceValue = tonumber(desiredPrice) or desiredPrice

	for startTime, listingItem in pairs(listingTable) do
		local sellerMatches = seller == nil or seller == listingItem["seller"]
		local listingStackCount = tonumber(listingItem["stackCount"]) or listingItem["stackCount"]
		local listingDesiredPrice = tonumber(listingItem["desiredPrice"]) or listingItem["desiredPrice"]
		if sellerMatches
			and KelaPadUI.CompareLink(itemLink, listingItem["itemLink"])
			and listingStackCount == stackCountValue
			and listingDesiredPrice == desiredPriceValue
			and listingItem["guildName"] == guildName then
			-- ATT replays the last 30 days of sales on every login; a sale that
			-- was already applied must not close a second identical listing.
			-- Entries sold before saleTime was stored are recognised by their
			-- start time plus the recorded period.
			local sameSale = saleTime and (listingItem["saleTime"] == saleTime
				or (listingItem["saleTime"] == nil and listingItem["result"] == KPUI_LISTING_SOLD
					and listingItem["period"] and math.abs(startTime + listingItem["period"] - saleTime) < 1))
			if sameSale then
				removed = true
				break
			end
			-- Of the listings that fit, the latest one that started before the removal (not whichever pairs() meets first).
			if listingItem["result"] == KPUI_LISTING_TRADED and startTime <= removingTime and (not matchStartTime or startTime > matchStartTime) then
				match = listingItem
				matchStartTime = startTime
			end
		end
	end

	if not removed and match then
		KelaPadUI.SetValueIfNil(match, "period", removingTime - matchStartTime)
		match["result"] = result
		match["saleTime"] = saleTime
		removed = true
	end

	if not removed and unknownMustAdd then
		while listingTable[listingTime] do
			listingTime = listingTime + 0.001
		end
		listingTable[listingTime] = {
			["itemLink"] = itemLink,
			["stackCount"] = stackCount,
			["guildId"] = currentGuildId,
			["guildName"] = guildName,
			["desiredPrice"] = desiredPrice,
			["period"] = removingTime - listingTime,
			["result"] = result,
			["saleTime"] = saleTime,
			["seller"] = GetUnitDisplayName("player"),
		}
	end
end

function KelaPadUI.GetItemLinkListingTable(itemLink)
	local listingItemsTable = {}
	local listingTable = GetListingTable()
	if not listingTable or not itemLink then
		return listingItemsTable
	end

	for listingTime, listingItem in pairs(listingTable) do
		if type(listingItem) == "table" and KelaPadUI.CompareLink(itemLink, listingItem["itemLink"]) then
			listingItemsTable[listingTime] = listingItem
		end
	end

	return listingItemsTable
end

-- Listing results used to be stored as icon markup with the old folder path.
local function KelaMigrateListingResults()
	local listingTable = GetListingTable()
	if not listingTable then
		return
	end
	for _, listingItem in pairs(listingTable) do
		local result = type(listingItem) == "table" and listingItem["result"]
		if type(result) == "string" and not KelaPadUI.ListingResultIcons[result] then
			for code in pairs(KelaPadUI.ListingResultIcons) do
				if zo_plainstrfind(result, "/" .. code .. ".dds") then
					listingItem["result"] = code
					break
				end
			end
		end
	end
end

local function KelaCleanupListingHistory()
	local listingTable = GetListingTable()
	if not listingTable then
		return
	end

	local checkingTimeStamp = GetTimeStamp() - (KELA_LISTING_DATA_RETENTION_PERIOD * ZO_ONE_DAY_IN_SECONDS)
	for listingTime, data in pairs(listingTable) do
		if type(listingTime) == "number" and listingTime < checkingTimeStamp then
			listingTable[listingTime] = nil
		end
	end
end

local function KelaUpdateGuildList()
	if not KelaPadUI.TradingHouse.listingData then
		return
	end

	KelaPadUI.SetValueIfNil(KelaPadUI.TradingHouse.listingData, "guildsTable", {})
	local guildsTable = KelaPadUI.TradingHouse.listingData["guildsTable"]

	for i = 1, GetNumGuilds() do
		local guildId = GetGuildId(i)
		local guildName = GetGuildName(guildId)
		if guildName ~= "" then
			KelaPadUI.SetValueIfNil(guildsTable, guildName, {})
			if type(guildsTable[guildName]) ~= "table" then
				guildsTable[guildName] = {}
			end
			guildsTable[guildName]["guildId"] = guildId
		end
	end
end

local function GetATTSalesTables()
	local salesModule = ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales
	return salesModule and salesModule.SalesTables
end

local function ForEachATTSale(callback)
	local salesTables = GetATTSalesTables()
	if not salesTables then
		return false
	end

	local serverName = GetWorldName()
	for i = 1, #salesTables do
		local serverData = salesTables[i] and salesTables[i][serverName]
		local sales = serverData and serverData.sales
		if sales then
			for _, sale in pairs(sales) do
				if type(sale) == "table" then
					callback(sale)
				end
			end
		end
	end

	return true
end

-- Adds one ATT sale to the per-category guild statistics when it falls inside
-- the analysis period.
local function AddSaleToGuildStat(sale, statCutoff)
	local eventTimeStamp = tonumber(sale["timeStamp"])
	local guildName = sale["guildName"]
	local itemLink = sale["itemLink"]
	if eventTimeStamp and eventTimeStamp > statCutoff and guildName and guildName ~= "" and itemLink then
		local category = KelaPadUI.GetItemTradeCategory(itemLink)
		KelaPadUI.SetValueIfNil(KelaPadUI.ATTGuildStat, category, {})
		KelaPadUI.SetValueIfNil(KelaPadUI.ATTGuildStat[category], guildName, { ["price"] = 0, ["quantity"] = 0 })
		local guildStat = KelaPadUI.ATTGuildStat[category][guildName]
		guildStat["price"] = (tonumber(guildStat["price"]) or 0) + (tonumber(sale["price"]) or 0)
		guildStat["quantity"] = (tonumber(guildStat["quantity"]) or 0) + (tonumber(sale["quantity"]) or 0)
	end
end

local function GetGuildStatCutoff()
	return GetTimeStamp() - KelaPadUI.GetATTAnalysisPeriod() * ZO_ONE_DAY_IN_SECONDS
end

local function KelaUpdateGuildATTStat()
	if not GetATTSalesTables() then
		return false
	end

	KelaPadUI.ATTGuildStat = {}
	local statCutoff = GetGuildStatCutoff()
	ForEachATTSale(function(sale)
		AddSaleToGuildStat(sale, statCutoff)
	end)
	return true
end

-- The analysis-period slider changes the value one step at a time, and every
-- recompute walks all ATT sales, so recompute once the value settles. Nothing
-- to do until trading history has been set up.
local GUILD_STAT_UPDATE_NAME = "KelaPadUIEnhanced_ATTGuildStat"
function KelaPadUI.RequestGuildATTStatUpdate()
	if not KelaPadUI.TradingHouse.listingData then
		return
	end
	EVENT_MANAGER:UnregisterForUpdate(GUILD_STAT_UPDATE_NAME)
	EVENT_MANAGER:RegisterForUpdate(GUILD_STAT_UPDATE_NAME, 500, function()
		EVENT_MANAGER:UnregisterForUpdate(GUILD_STAT_UPDATE_NAME)
		KelaUpdateGuildATTStat()
	end)
end

-- One pass over the ATT sales at load: closes sold listings in the trading
-- history and builds the guild statistics.
local function KelaSetupATTFunctions()
	if not GetATTSalesTables() then
		return false
	end

	local playerName = GetUnitDisplayName("player")
	local now = GetTimeStamp()
	local listingCutoff = now - KELA_LISTING_DATA_RETENTION_PERIOD * ZO_ONE_DAY_IN_SECONDS
	local statCutoff = GetGuildStatCutoff()
	KelaPadUI.ATTGuildStat = {}
	ForEachATTSale(function(sale)
		AddSaleToGuildStat(sale, statCutoff)
		local sellerName = sale["sellerName"]
		if sellerName == playerName then
			local eventTimeStamp = tonumber(sale["timeStamp"])
			if eventTimeStamp and eventTimeStamp > listingCutoff then
				KelaPadUI.RemoveFromListingTable(
					nil,
					sale["quantity"],
					sale["price"],
					nil,
					sale["itemLink"],
					sellerName,
					now - eventTimeStamp,
					sale["guildName"]
				)
			end
		end
	end)
	return true
end

local attSetupAttempts = 0
local function TryATTSetup()
	attSetupAttempts = attSetupAttempts + 1
	if KelaSetupATTFunctions() then
		return
	end
	if attSetupAttempts < 10 then
		zo_callLater(TryATTSetup, 1000)
	end
end

-- The guilds and the account name are not reliable at EVENT_ADD_ON_LOADED, so the work that
-- reads them waits for the first EVENT_PLAYER_ACTIVATED.
local ACTIVATED_EVENT_NAME = "KelaPadUIEnhanced_TradingHistoryActivated"
local function OnPlayerActivatedTradingHistory()
	EVENT_MANAGER:UnregisterForEvent(ACTIVATED_EVENT_NAME, EVENT_PLAYER_ACTIVATED)
	KelaUpdateGuildList()
	if ArkadiusTradeTools then
		attSetupAttempts = 0
		TryATTSetup()
	end
end

function KelaPadUI.InitializeTradingHistory()
	if KelaPadUI.TradingHouse.buyingData and KelaPadUI.TradingHouse.listingData then
		return true
	end

	if type(KelaPadUIEnhanced_SV) ~= "table" then
		KelaPadUIEnhanced_SV = {}
	end

	-- The old companion add-ons' saved variables are not declared any more, so there is
	-- nothing to import: a missing table starts empty.
	-- Purchases, listings and guilds belong to the server they happened on.
	KelaPadUI.TradingHouse.buyingData = KelaPadUI.GetServerSavedTable("buyingData", "buyingData")
	KelaPadUI.TradingHouse.listingData = KelaPadUI.GetServerSavedTable("listingData", "listingData")

	KelaPadUI.SetValueIfNil(KelaPadUI.TradingHouse.buyingData, "buyingTable", {})
	KelaPadUI.SetValueIfNil(KelaPadUI.TradingHouse.listingData, "listingTable", {})
	KelaPadUI.SetValueIfNil(KelaPadUI.TradingHouse.listingData, "guildsTable", {})

	KelaMigrateListingResults()
	KelaCleanupBuyingHistory()
	KelaCleanupListingHistory()

	if not KelaPadUI.KelaTradingHistoryEventsRegistered then
		-- Guild store purchases arrive in the backpack, or in the craft bag for
		-- materials with ESO Plus. One registration per bag; each keeps its
		-- filters in one call, as a second call replaces the first.
		for _, bagId in ipairs({ BAG_BACKPACK, BAG_VIRTUAL }) do
			local namespace = "KelaPadUI_TradingHistoryInventory" .. bagId
			EVENT_MANAGER:RegisterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, KelaOnTradingHistoryInventoryChanged)
			EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
				REGISTER_FILTER_BAG_ID, bagId,
				REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
		end
		KelaPadUI.KelaTradingHistoryEventsRegistered = true
	end

	EVENT_MANAGER:RegisterForEvent(ACTIVATED_EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivatedTradingHistory)

	return true
end
