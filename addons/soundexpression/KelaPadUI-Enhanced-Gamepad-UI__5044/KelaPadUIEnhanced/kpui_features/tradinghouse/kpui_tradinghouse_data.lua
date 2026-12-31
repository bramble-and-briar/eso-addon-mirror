-- KelaPadUI TTC/ATT/Master Merchant trading-data helpers.

local KelaPadUI = KelaPadUI

local colors = KelaPadUI.Const.Colors

local function GetATTSalesModule()
	return ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales
end

local GetAnalysisStart = KelaPadUI.TradingHouse.GetAnalysisStart

-- An item's ATT sales in the analysis period with their lowest and highest unit price, average unit
-- price and quantity; nil without any. ATT returns its sales under the link it is asked for.
local function GetATTSales(itemLink)
	local salesModule = GetATTSalesModule()
	itemLink = salesModule and salesModule:NormalizeItemLink(itemLink)
	local sales = itemLink and salesModule:GetItemSalesInformation(itemLink, GetAnalysisStart())[itemLink]
	if not sales or next(sales) == nil then
		return nil
	end
	local minPrice, maxPrice, total, quantity = math.huge, 0, 0, 0
	for _, sale in pairs(sales) do
		local price = sale.price / sale.quantity
		minPrice = math.min(minPrice, price)
		maxPrice = price ~= math.huge and math.max(maxPrice, price) or maxPrice
		total = total + sale.price
		quantity = quantity + sale.quantity
	end
	if quantity == 0 then
		return nil
	end
	return sales, minPrice, maxPrice, math.attRound(total / quantity, 2), quantity
end

-- Master Merchant's numbers for an item, or nil: avgPrice, numSales, numItems,
-- and low/high when it has cached the item's graph. The call is the one
-- LibPrice makes (averageOnly, no graph); until Master Merchant has loaded its
-- sales it returns an empty table.
local function GetMasterMerchantStats(itemLink)
	if not MasterMerchant or not MasterMerchant.isInitialized or not MasterMerchant.GetTooltipStats then
		return nil
	end
	local stats = MasterMerchant:GetTooltipStats(itemLink, true, false)
	if not (stats and stats.avgPrice and stats.avgPrice > 0) then
		return nil
	end
	local graph = type(stats.graphInfo) == "table" and stats.graphInfo or nil
	return
	{
		avgPrice = stats.avgPrice,
		numSales = stats.numSales or 0,
		numItems = stats.numItems or 0,
		low = graph and graph.low or nil,
		high = graph and graph.high or nil,
	}
end

-- Price providers for the item tooltip. Each one reports the same shape, so
-- the tooltip loops over them and a new provider is one more entry:
--   { id, color (hex), isLoaded(), showNoData, GetStats(itemLink) }
-- GetStats returns nil when the provider has no data for the item, or
--   { headline = the single price to show (nil for none), avg, min, max,
--     count, countLabel }
-- Their order is the order they show in.
local PRICE_PROVIDERS =
{
	{
		id = "ATT",
		color = "1fe095",
		showNoData = true,
		isLoaded = function()
			return ArkadiusTradeTools ~= nil
		end,
		GetStats = function(itemLink)
			local sales, minPrice, maxPrice, average = GetATTSales(itemLink)
			if not sales then
				return nil
			end
			return
			{
				headline = average,
				avg = average, min = minPrice, max = maxPrice,
				count = #sales, countLabel = KELA_PRICE_SALES,
			}
		end,
	},
	{
		id = "TTC",
		color = "1fcae0",
		showNoData = true,
		isLoaded = function()
			return TamrielTradeCentre ~= nil and TamrielTradeCentrePrice ~= nil
		end,
		GetStats = function(itemLink)
			local info = TamrielTradeCentrePrice:GetPriceInfo(itemLink)
			if not info then
				return nil
			end
			-- TTC shows its suggested price as a range, from the price to 1.25 times it
			-- (TamrielTradeCentrePrice.lua:133). The headline is the middle of that range,
			-- 1.125 times the suggested price, so it sits beside the other providers' averages.
			local headline = info.SuggestedPrice or info.Avg
			return
			{
				headline = headline and headline * 1.125 or nil,
				avg = info.Avg, min = info.Min, max = info.Max,
				count = info.EntryCount, countLabel = KELA_PRICE_LISTINGS,
			}
		end,
	},
	{
		id = "MM",
		color = "7171d1",
		showNoData = true,
		isLoaded = function()
			return MasterMerchant ~= nil
		end,
		GetStats = function(itemLink)
			local stats = GetMasterMerchantStats(itemLink)
			if not stats then
				return nil
			end
			return
			{
				headline = stats.avgPrice,
				avg = stats.avgPrice,
				min = stats.low, max = stats.high,
				count = stats.numSales, countLabel = KELA_PRICE_SALES,
			}
		end,
	},
}

-- What the item tooltip shows for an item: one line per loaded provider and the
-- average price, the average of the providers' headlines (nil when none
-- has a price). A line reads "TTC  3,400   12 Listings  |  2,900 - 4,100", with
-- the provider's color on its name and the details in grey.
function KelaPadUI.GetPriceSummary(itemLink)
	local lines = {}
	local total, count = 0, 0
	for _, provider in ipairs(PRICE_PROVIDERS) do
		if provider.isLoaded() then
			local stats = provider.GetStats(itemLink)
			local name = "|c" .. provider.color .. provider.id .. "|r"
			if stats and stats.headline then
				total = total + stats.headline
				count = count + 1
				-- Average first, then how many listings or sales it rests on, then the range.
				local details = {}
				if stats.count and stats.countLabel then
					details[#details + 1] = KelaPadUI.LocalizedFormatNumber(stats.count, 0) .. " " .. GetString(stats.countLabel)
				end
				if stats.min and stats.max then
					details[#details + 1] = KelaPadUI.LocalizedFormatNumber(stats.min, 0) .. " - " .. KelaPadUI.LocalizedFormatNumber(stats.max, 0)
				end
				local line = name .. "  " .. colors.COLOR_WHITE:Colorize(KelaPadUI.LocalizedFormatNumber(stats.headline, 0))
				if #details > 0 then
					line = line .. "   " .. colors.COLOR_LIGHT_GREY:Colorize(table.concat(details, "  |  "))
				end
				lines[#lines + 1] = line
			elseif stats or provider.showNoData then
				lines[#lines + 1] = name .. "  " .. colors.COLOR_LIGHT_GREY:Colorize("N/A")
			end
		end
	end
	return lines, count > 0 and total / count or nil
end

-- ATT's numbers for an item, or nil. The suggested price is the average of the fullest quarter of the
-- price range (the lowest and highest 5% left out), when that quarter has at least three sales.
local function GetATTPrices(itemLink)
	local sales, minPrice, maxPrice, average, quantity = GetATTSales(itemLink)
	if not sales then
		return nil
	end
	local quarters = { {}, {}, {}, {} }
	local range = maxPrice - minPrice
	local guildsInfo, guildsPrice = {}, {}
	for _, sale in pairs(sales) do
		local price = sale.price / sale.quantity
		local index = 1
		while index < 4 and price >= minPrice + range * 0.25 * index do
			index = index + 1
		end
		if (index > 1 or price >= minPrice * 1.05) and (index < 4 or price <= maxPrice * 0.95) then
			table.insert(quarters[index], price)
		end
		guildsInfo[sale.guildName] = (guildsInfo[sale.guildName] or 0) + sale.quantity
		guildsPrice[sale.guildName] = (guildsPrice[sale.guildName] or 0) + sale.price
	end
	for guildName, guildQuantity in pairs(guildsInfo) do
		guildsPrice[guildName] = math.attRound(guildsPrice[guildName] / guildQuantity, 2)
	end

	local fullest = quarters[1]
	for _, quarter in ipairs(quarters) do
		if #quarter > #fullest then
			fullest = quarter
		end
	end
	local suggestedPrice = 0
	if #fullest >= 3 then
		for _, price in ipairs(fullest) do
			suggestedPrice = suggestedPrice + price
		end
		suggestedPrice = math.attRound(suggestedPrice / #fullest, 2)
	end
	return
	{
		Avg = average, Min = minPrice, Max = maxPrice,
		EntryCount = #sales, AmountCount = quantity,
		SuggestedPrice = suggestedPrice,
		Vouchers = GetItemLinkItemType(itemLink) == ITEMTYPE_MASTER_WRIT and GetATTSalesModule():GetVoucherCount(itemLink) or 0,
		GuildsInfo = guildsInfo, GuildsPrice = guildsPrice,
	}
end

-- The parts of a master writ or a recipe with ATT's price for each, { itemLink, quantity, price }, or
-- nil for other items and without ATT.
function KelaPadUI.GetCurrentATTCraftingInfo(itemLink)
	local salesModule = GetATTSalesModule()
	if not salesModule then
		return nil
	end
	local components = {}
	local itemType = GetItemLinkItemType(itemLink)
	if itemType == ITEMTYPE_MASTER_WRIT then
		components = salesModule:GetCrafingComponentPrices(itemLink, GetAnalysisStart())
	elseif itemType == ITEMTYPE_RECIPE then
		for i = 1, GetItemLinkRecipeNumIngredients(itemLink) do
			local ingredientLink = GetItemLinkRecipeIngredientItemLink(itemLink, i)
			components[i] =
			{
				itemLink = ingredientLink,
				quantity = select(3, GetItemLinkRecipeIngredientInfo(itemLink, i)),
				price = salesModule:GetAveragePricePerItem(ingredientLink, GetAnalysisStart()),
			}
		end
	end
	return #components > 0 and components or nil
end

-- Draws an item's ATT sales, with the current ATT and TTC suggested prices as markers at "now".
function KelaPadUI.UpdateATTGraph(itemLink, graphControl, prices)
	local graph = graphControl.object
	graph:Clear()
	local sales, minPrice, maxPrice = GetATTSales(itemLink)
	if not sales then
		minPrice, maxPrice = 0, 0
	end
	-- Widen the range to include the TTC suggested price; 0 means TTC has no
	-- data for the item (or is not installed) and must not stretch the axis.
	local suggestedTTC, suggestedATT = prices.TTC.SuggestedPrice, prices.ATT.SuggestedPrice
	if suggestedTTC > 0 then
		minPrice = math.min(minPrice, suggestedTTC)
		maxPrice = math.max(maxPrice, suggestedTTC)
	end

	local L = GetATTSalesModule().Localization
	local days = KelaPadUI.GetATTAnalysisPeriod()
	local function PriceLabel(price)
		return ArkadiusTradeTools:LocalizeDezimalNumber(math.attRound(price, 2)) .. " |t16:16:EsoUI/Art/currency/currency_gold.dds|t"
	end
	graph:SetRange(GetAnalysisStart(), GetTimeStamp(), minPrice, maxPrice)
	graph:SetXLabels(-days .. " " .. L["ATT_STR_DAYS"], -days / 2 .. " " .. L["ATT_STR_DAYS"], L["ATT_STR_NOW"])
	graph:SetYLabels(PriceLabel(maxPrice), "", PriceLabel(minPrice))

	for _, sale in pairs(sales or {}) do
		graph:AddDot(sale.timeStamp, sale.price / sale.quantity, ArkadiusTradeTools:GetGuildColor(sale.guildName))
	end
	if suggestedATT ~= 0 then
		graph:AddDot(GetTimeStamp(), suggestedATT, colors.COLOR_ATT)
	end
	if suggestedTTC ~= 0 then
		graph:AddDot(GetTimeStamp(), suggestedTTC, colors.COLOR_TTC)
	end
end

-- Deal ratings, 0 (no price to compare with) to 5.
local RATING_COLORS =
{
	[0] = colors.COLOR_GREY,
	colors.COLOR_DEALTERRIBLE,
	colors.COLOR_DEALBAD,
	colors.COLOR_DEALNORMAL,
	colors.COLOR_DEALGOOD,
	colors.COLOR_DEALGREAT,
}
-- The rating when the recommended price is more than this many times the asking price. For your own
-- listings a price far below the recommended one is a bad deal.
local RATING_STEPS = { 1.5, 1.1, 0.9, 0.5, 0 }
local RATINGS =
{
	GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS = { 5, 4, 3, 2, 1 },
	GAMEPAD_TRADING_HOUSE_LISTINGS = { 2, 4, 5, 3, 1 },
}
local PROVIDER_ORDER = { { id = "TTC", color = colors.COLOR_TTC }, { id = "ATT", color = colors.COLOR_ATT }, { id = "MM", color = colors.COLOR_MM } }

-- The recommended price of a stack (or of all of a master writ's vouchers), and how good a deal the
-- asking price is in the guild store's results and listings scenes. Returns:
--   suggested   each provider's price for one, 0 without one: { TTC, ATT, MM }
--   average     the average of those that have one, and count, how many do
--   scale       the stack size, or the voucher count of a master writ
--   price       the recommended price for all of them, 0 without any; suffix, where it came from
--   rating      0 to 5 and color, its color (nil in other scenes)
function KelaPadUI.GetDeal(prices, data, currentScene, stackCount)
	local vouchers = prices.ATT.Vouchers
	local deal = { suggested = {}, scale = vouchers ~= 0 and vouchers or stackCount or (data and data.stackCount) or 1 }
	local sum, count, only = 0, 0, nil
	for _, provider in ipairs(PROVIDER_ORDER) do
		local price = math.floor(prices[provider.id].SuggestedPrice)
		deal.suggested[provider.id] = price
		if price ~= 0 then
			sum, count, only = sum + price, count + 1, provider
		end
	end
	deal.count = count
	deal.average = count > 0 and sum / count or 0
	deal.price = count > 0 and sum * deal.scale / count or 0
	deal.suffix = ""
	if deal.price ~= 0 then
		deal.suffix = count > 1 and colors.COLOR_WHITE:Colorize(" (AVG)") or only.color:Colorize(" ("..only.id..")")
	end

	local ratings = data and RATINGS[currentScene]
	if ratings then
		deal.rating = 0
		if deal.price ~= 0 then
			local askingPrice = data.purchasePrice or data.stackSellPrice
			for index, step in ipairs(RATING_STEPS) do
				if deal.price > askingPrice * step then
					deal.rating = ratings[index]
					break
				end
			end
		end
		deal.color = RATING_COLORS[deal.rating]
	end
	return deal
end

-- Rating from where the unit price sits in the provider's min/avg/max range;
-- used when there is no suggested price to compare against.
local function KelaRateAgainstRange(unitPrice, priceInfo)
	local avgPrice, minPrice, maxPrice = priceInfo.Avg, priceInfo.Min, priceInfo.Max
	if avgPrice == 0 or unitPrice == avgPrice then
		return 0
	elseif unitPrice <= minPrice + (avgPrice - minPrice) * 0.1 then
		return 5
	elseif unitPrice <= minPrice + (avgPrice - minPrice) * 0.7 then
		return 4
	elseif unitPrice <= avgPrice + (maxPrice - avgPrice) * 0.3 then
		return 3
	elseif unitPrice <= avgPrice + (maxPrice - avgPrice) * 0.7 then
		return 2
	end
	return 1
end

-- Price lookups for guild-store search results. One page can list the same
-- item many times, and the filter, row setup and row recycling all need the
-- price, so lookups are cached by link until the results screen shows again.
local searchPriceCache = {}
local searchPriceCacheSize = 0
local SEARCH_PRICE_CACHE_LIMIT = 1000

function KelaPadUI.ClearSearchPriceCache()
	searchPriceCache = {}
	searchPriceCacheSize = 0
end

-- Deal rating (0-5) and price colour for a search result, computed once per
-- item data. Falls back to the provider's price range when no suggested price
-- exists, as the filter and the row colour always did.
function KelaPadUI.GetSearchItemDeal(itemData)
	if itemData.kelaDealValue == nil then
		local link = itemData.itemLink
		local prices = searchPriceCache[link]
		if not prices then
			if searchPriceCacheSize >= SEARCH_PRICE_CACHE_LIMIT then
				KelaPadUI.ClearSearchPriceCache()
			end
			prices = KelaPadUI.GetItemPrices(link)
			searchPriceCache[link] = prices
			searchPriceCacheSize = searchPriceCacheSize + 1
		end
		local rating = KelaPadUI.GetDeal(prices, itemData, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS").rating
		if rating == 0 then
			rating = KelaRateAgainstRange(itemData.purchasePricePerUnit, prices.TTC.Has and prices.TTC or prices.ATT)
		end
		itemData.kelaDealValue = rating
		itemData.kelaDealColor = rating > 0 and RATING_COLORS[rating] or colors.COLOR_WHITE
	end
	return itemData.kelaDealValue, itemData.kelaDealColor
end

-- Every provider's prices for an item, { TTC, ATT, MM, hasPrice }. Each provider has the same fields,
-- with 0 for a number it does not have; Available is whether it is installed, Has whether it has data.
function KelaPadUI.GetItemPrices(itemLink)
	local hasTTC = TamrielTradeCentre ~= nil and TamrielTradeCentrePrice ~= nil
	local ttc = hasTTC and TamrielTradeCentrePrice:GetPriceInfo(itemLink) or nil
	local att = GetATTPrices(itemLink)
	local mmStats = GetMasterMerchantStats(itemLink)
	local mm = mmStats and
	{
		Avg = mmStats.avgPrice, Min = mmStats.low, Max = mmStats.high,
		EntryCount = mmStats.numSales, AmountCount = mmStats.numItems,
		SuggestedPrice = mmStats.avgPrice,
	}
	local function Prices(isAvailable, info)
		local prices = { Available = isAvailable, Has = info ~= nil, Vouchers = 0, GuildsInfo = {}, GuildsPrice = {} }
		for _, field in ipairs({ "Avg", "Min", "Max", "EntryCount", "AmountCount", "SuggestedPrice" }) do
			prices[field] = info and info[field] or 0
		end
		return prices
	end
	local prices =
	{
		TTC = Prices(hasTTC, ttc),
		ATT = Prices(GetATTSalesModule() ~= nil, att),
		MM = Prices(MasterMerchant ~= nil, mm),
		hasPrice = (ttc or att or mm) ~= nil,
	}
	if att then
		prices.ATT.Vouchers, prices.ATT.GuildsInfo, prices.ATT.GuildsPrice = att.Vouchers, att.GuildsInfo, att.GuildsPrice
	end
	return prices
end

-- Deal rating for the trading-house browse and listings scenes as a colored
-- value plus its price source (for example "Good (AVG)"), or nil where no
-- rating applies.
function KelaPadUI.GetDealRatingText(prices, selectedData, currentScene, stackCount)
	local deal = KelaPadUI.GetDeal(prices, selectedData, currentScene, stackCount)
	return deal.rating and deal.color:Colorize(GetString("KELA_TRADING_DEALRATING", deal.rating))..deal.suffix
end
