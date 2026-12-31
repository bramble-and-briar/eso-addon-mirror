-- KelaPadUI trading-house tooltip layouts.

local KelaPadUI = KelaPadUI

local TradingHouse = KelaPadUI.TradingHouse
local colors = KelaPadUI.Const.Colors
local UseControl = TradingHouse.UseControl
local HideControls = TradingHouse.HideControls
local AddTextSection = TradingHouse.AddTextSection
local AddClearLine = TradingHouse.AddClearLine
local AddPriceSections = TradingHouse.AddPriceSections
local IsKPUITradingHouseSettingEnabled = TradingHouse.IsKPUITradingHouseSettingEnabled

-- The buy confirmation shows the hovered item's deal rating by overriding the
-- core dialog strings. Keep the core text so an item without price data does
-- not inherit the previous item's rating.
local CORE_CONFIRM_BUY_TEXT = GetString(SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_DIALOG_TEXT)
local CORE_CONFIRM_BUY_MULTIPLE_TEXT = GetString(SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_MULTIPLE_DIALOG_TEXT)

local function SetBuyDialogDealText(dealText)
	SafeAddString(SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_DIALOG_TEXT,
		dealText and GetString(KELA_TRADING_TRADING_CONFIRM_BUY).."\n\n"..dealText or CORE_CONFIRM_BUY_TEXT, 1)
	SafeAddString(SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_MULTIPLE_DIALOG_TEXT,
		dealText and GetString(KELA_TRADING_TRADING_CONFIRM_BUY_MULT).."\n\n"..dealText or CORE_CONFIRM_BUY_MULTIPLE_TEXT, 0)
end

-- Empties a crafting tooltip and returns its tip, with the item's icon.
local function StartTip(craftingTooltip, itemLink, icon)
	craftingTooltip.scrollTooltip:ResetToTop()
	local tip = craftingTooltip.tip
	tip:ClearLines()
	if tip.icon and itemLink ~= "" then
		tip.icon:SetTexture(icon or GetItemLinkIcon(itemLink))
		tip.icon:SetHidden(false)
	end
	return tip
end

-- The price tooltip beside a crafting station's result. `surface` names its control set; the options
-- are AddPriceSections' and icon.
function TradingHouse.LayoutStationPrices(surface, craftingTooltip, itemLink, options)
	local tip = StartTip(craftingTooltip, itemLink, options.icon)
	if itemLink == "" then
		HideControls(surface)
		return
	end
	local section = tip:AcquireSection(tip:GetStyle("bodySection1"))
	section:AddLine(GetString(KELA_TRADING_TRADING_INFO))
	section:AddLine(" ")
	tip:AddSection(section)
	AddPriceSections(surface, tip, section, itemLink, KelaPadUI.GetItemPrices(itemLink), options)
end

-- The improvement scene's two tooltips: the source item, or the result when craftingSkillType is given.
function KelaPadUI.TooltipLayouts.LayoutSmithingTradingTooltip(craftingTooltip, bagId, slotIndex, craftingSkillType, itemUniqueId, selectedData)
	local surface = craftingSkillType and "result" or "source"
	local itemLink, icon
	if craftingSkillType then
		itemLink = GetSmithingImprovedItemLink(bagId, slotIndex, craftingSkillType)
		icon = select(2, GetSmithingImprovedItemInfo(bagId, slotIndex, craftingSkillType))
	else
		itemLink = GetItemLink(bagId, slotIndex)
	end
	local tip = StartTip(craftingTooltip, itemLink, icon)

	if itemLink == "" then
		HideControls(surface)
	else
		if not IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_CRAFTING) then
			KelaPadUI.SmithingImprovedTooltipType = 0
		end
		if KelaPadUI.SmithingImprovedTooltipType == 0 then
			HideControls("source")
			HideControls("result")
			if craftingSkillType then
				tip:LayoutImproveResultSmithingItem(bagId, slotIndex, craftingSkillType)
			else
				tip:LayoutImproveSourceSmithingItem(bagId, slotIndex)
			end
		else
			local purchase = TradingHouse.GetPurchase(itemUniqueId)
			tip:AddItemTitle(itemLink, GetItemLinkName(itemLink)..(purchase and " *" or ""))
			AddPriceSections(surface, tip, AddTextSection(tip, nil, 0, " "), itemLink, KelaPadUI.GetItemPrices(itemLink),
				{ selectedData = selectedData, purchase = purchase, hasQuality = true })
		end
	end

	if craftingSkillType and IsItemBoPAndTradeable(bagId, slotIndex) then
		local section = tip:AcquireSection(tip:GetStyle("bodySection"))
		section:AddLine(GetString(SI_SMITHING_IMPROVEMENT_TRADE_BOP_WILL_BECOME_UNTRADEABLE), tip:GetStyle("bodyDescription"), tip:GetStyle("failed"))
		tip:AddSection(section)
	end
end

-- The guild on sale, with its listings, and where its trader is.
local function AddGuildSection(tooltip)
	local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection1"))
	local guildId = GetSelectedTradingHouseGuildId()
	local guildName = GetGuildName(guildId)
	if guildId and guildName ~= "" then
		local currentListings, maxListings = GetTradingHouseListingCounts()
		section:AddLine(colors.GENERAL_COLOR_NORMAL:Colorize(GetString(SI_GAMEPAD_GUILD_BANK_GUILD_FOOTER_LABEL))..": "
			..zo_iconFormat(ZO_GetLargeAllianceSymbolIcon(GetGuildAlliance(guildId)), 22, 22).." "
			..TradingHouse.GetGuildColor(guildName):Colorize(guildName.." ("..currentListings.."/"..maxListings..")"), tooltip:GetStyle("bodyHeader"))
	end
	local traderLocation = guildId and GetGuildOwnedKioskInfo(guildId)
	if not traderLocation or traderLocation == "" then
		traderLocation = GetString(SI_GUILD_NO_HIRED_TRADER)
	end
	section:AddLine(colors.GENERAL_COLOR_NORMAL:Colorize(GetString(SI_GUILD_TRADER_OWNERSHIP_HEADER))..": "..zo_strformat(SI_GUILD_HIRED_TRADER, traderLocation), tooltip:GetStyle("bodyHeader"))
	tooltip:AddSection(section)
end

-- The price tooltip beside the game's own item tooltip (guild store, bank, vendors, extraction).
-- options (all optional): parentControl, isLeft (to the left of parentControl), offsetX, itemUniqueId
function KelaPadUI.TooltipLayouts.LayoutTradingTooltip(self, currentScene, itemLink, selectedData, options)
	KelaPadUI.TradingHouseSelectedData = selectedData

	local tooltipInfo = KelaPadUI.GamepadTooltips:GetTooltipInfo(KelaPadUI.TooltipType.TRADING)
	tooltipInfo.bgType = options.isLeft and GAMEPAD_TOOLTIP_DARK_BG or GAMEPAD_TOOLTIP_NORMAL_BG

	if SCENE_MANAGER:GetCurrentScene():GetName() == "tradingHousePreview_Gamepad" or ITEM_PREVIEW_GAMEPAD:IsInteractionCameraPreviewEnabled() then
		KelaPadUI.GamepadTooltips:HideTooltip(KelaPadUI.TooltipType.TRADING)
		return
	end

	local control, parentControl, offsetX = tooltipInfo.control, options.parentControl, options.offsetX
	control:ClearAnchors()
	if options.isLeft then
		control:SetAnchor(TOPRIGHT, parentControl, TOPLEFT, -offsetX, 0)
		control:SetAnchor(BOTTOMRIGHT, parentControl, BOTTOMLEFT, -offsetX, 0)
	else
		control:SetAnchor(TOPLEFT, parentControl, TOPRIGHT, offsetX, 0)
		control:SetAnchor(BOTTOMLEFT, parentControl, BOTTOMRIGHT, offsetX, 0)
	end

	local isTradingHouse = KelaPadUI.IsSceneTradingHouse(currentScene)
	if isTradingHouse then
		AddGuildSection(self)
	end
	if not itemLink then
		HideControls("trading")
		KelaPadUI.GamepadTooltips:HideTooltip(KelaPadUI.TooltipType.TRADING)
		return
	end

	local stackCount = selectedData and selectedData.stackCount or 1
	local prices = KelaPadUI.GetItemPrices(itemLink)
	local purchase = TradingHouse.GetPurchase(options.itemUniqueId)
	local lastControl

	-- How the guilds do with this type of item
	local tradeCategory = ArkadiusTradeTools and isTradingHouse and IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_GUILDSTAT)
		and KelaPadUI.GetItemTradeCategory(itemLink)
	local hasGuildStat = tradeCategory and KelaPadUI.ATTGuildStat[tradeCategory] ~= nil
	if hasGuildStat then
		lastControl = AddTextSection(self, nil, 0, colors.GENERAL_COLOR_NORMAL:Colorize(GetString(KELA_TRADING_TRADING_ITEMTYPE))
			..GetString("KELA_TRADING_ITEMTYPE_SALES_BYGUILDS", tradeCategory), self:GetStyle("bodyHeader"))
	end

	-- The deal rating sits above the item name, styled like the item type line. Trading house only.
	local dealRatingText = prices.hasPrice and KelaPadUI.GetDealRatingText(prices, selectedData, currentScene, stackCount)
	if dealRatingText then
		lastControl = AddTextSection(self, lastControl, 0, colors.GENERAL_COLOR_NORMAL:Colorize(GetString(KELA_TRADING_DEAL_EVALUATION)).." "..dealRatingText, self:GetStyle("bodyHeader"))
	end
	local itemName = GetItemQualityColor(GetItemLinkDisplayQuality(itemLink)):Colorize(zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink)))
	lastControl = AddTextSection(self, lastControl, 10, itemName..(purchase and " *" or ""), self:GetStyle("title"))

	if hasGuildStat then
		lastControl = UseControl("trading", "guildStat", self):Fill(tradeCategory, lastControl)
		-- Keep the Sales/Offers table a line below the guild statistics table above it.
		if prices.hasPrice then
			lastControl = AddClearLine(self, lastControl)
		end
	else
		HideControls("trading", "guildStat")
	end

	local dealText
	lastControl, dealText = AddPriceSections("trading", self, lastControl, itemLink, prices,
		{ scene = currentScene, selectedData = selectedData, stackCount = stackCount, purchase = purchase, hasQuality = true })
	SetBuyDialogDealText(dealText)

	-- What a recipe or a raw material makes
	local productLink = IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_PRODUCTION) and TradingHouse.GetProductLink(itemLink)
	local productPrices = productLink and KelaPadUI.GetItemPrices(productLink)
	if productPrices and productPrices.hasPrice then
		lastControl = UseControl("trading", "product", self):Fill(productLink, productPrices, lastControl)
	else
		HideControls("trading", "product")
	end

	-- What a recipe or a master writ needs. Check the setting first: the lookup queries ATT for every part.
	local components = IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_COMPONENTS) and KelaPadUI.GetCurrentATTCraftingInfo(itemLink)
	if components then
		lastControl = UseControl("trading", "components", self):Fill(components, lastControl)
	else
		HideControls("trading", "components")
	end
	AddClearLine(self, lastControl, -15)
end
