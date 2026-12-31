-- KelaPadUI trading-house shared helpers, exported on KelaPadUI.TradingHouse.
-- Loads before the hooks, tooltip, data and custom-control modules.

local KelaPadUI = KelaPadUI

KelaPadUI.TradingHouse = KelaPadUI.TradingHouse or {}
local TradingHouse = KelaPadUI.TradingHouse

local colors = KelaPadUI.Const.Colors

KelaPadUI.KnownItemFilter = "ALL"
KelaPadUI.CurrentEffectDealSelectionIndex = 1
KelaPadUI.TradingHouseSelectedData = {}
KelaPadUI.SmithingImprovedTooltipType = 0

-- The deal filter's choices, 1 (all) to 5.
local RESUME_PRICE_COLORS = { [2] = colors.COLOR_WHITE, [3] = colors.COLOR_DEALNORMAL, [4] = colors.COLOR_DEALGOOD, [5] = colors.COLOR_DEALGREAT }

function TradingHouse.GetDealFilterText(index)
	local label = GetString("KELA_TRADING_RESUMEPRICE", index)
	local color = RESUME_PRICE_COLORS[index]
	return color and color:Colorize(label) or label
end

local TRADING_HOUSE_SCENES =
{
	TRADING_HOUSE_CREATE_LISTING_GAMEPAD = true,
	GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS = true,
	GAMEPAD_TRADING_HOUSE_LISTINGS = true,
	GAMEPAD_TRADING_HOUSE_SELL = true,
}
function KelaPadUI.IsSceneTradingHouse(currentScene)
	return TRADING_HOUSE_SCENES[currentScene] == true
end

-- The master trading setting, and `setting` too when one is given.
function TradingHouse.IsKPUITradingHouseSettingEnabled(setting)
	return KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_TRADE_ENABLED)
		and (not setting or KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, setting))
end
local IsKPUITradingHouseSettingEnabled = TradingHouse.IsKPUITradingHouseSettingEnabled

function TradingHouse.GetGuildColor(guildName)
	return ArkadiusTradeTools and ArkadiusTradeTools:GetGuildColor(guildName) or colors.COLOR_WHITE
end

local GLYPH_ITEM_TYPES = { [ITEMTYPE_GLYPH_ARMOR] = true, [ITEMTYPE_GLYPH_JEWELRY] = true, [ITEMTYPE_GLYPH_WEAPON] = true }

-- Item types that exist in every quality.
function TradingHouse.HasQualities(itemType)
	return GLYPH_ITEM_TYPES[itemType] or itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON
end

TradingHouse.ITEM_QUALITIES = { ITEM_QUALITY_NORMAL, ITEM_QUALITY_MAGIC, ITEM_QUALITY_ARCANE, ITEM_QUALITY_ARTIFACT, ITEM_QUALITY_LEGENDARY }

-- The same item in its other qualities: [quality] = link. LibItemLink builds them; without it, or for
-- items of one quality, the table is empty.
local function GetQualityLinks(itemLink)
	local links = {}
	local itemType = GetItemLinkItemType(itemLink)
	if not LIB_ITEM_LINK or not TradingHouse.HasQualities(itemType) then
		return links
	end
	local level, championPoints
	if GLYPH_ITEM_TYPES[itemType] then
		level, championPoints = GetItemLinkGlyphMinLevels(itemLink)
	else
		level, championPoints = GetItemLinkRequiredLevel(itemLink), GetItemLinkRequiredChampionPoints(itemLink)
	end
	local itemId = GetItemLinkItemId(itemLink)
	local enchantId = GetItemLinkFinalEnchantId(itemLink)
	local ownQuality = GetItemLinkQuality(itemLink)
	for _, quality in ipairs(TradingHouse.ITEM_QUALITIES) do
		if quality ~= ownQuality and itemId ~= 0 then
			local link = LIB_ITEM_LINK:BuildItemLink(itemId, quality, level, championPoints, nil, nil, enchantId)
			-- Some items do not exist in a quality: the link then comes back as another one.
			if link and GetItemLinkQuality(link) == quality then
				links[quality] = link
			end
		end
	end
	return links
end

-- What a recipe or a raw material makes.
function TradingHouse.GetProductLink(itemLink)
	if GetItemLinkItemType(itemLink) == ITEMTYPE_RECIPE then
		return GetItemLinkRecipeResultItemLink(itemLink)
	end
	return GetItemLinkRefinedMaterialItemLink(itemLink)
end

-- The saved purchase of an item, or nil.
function TradingHouse.GetPurchase(itemUniqueId)
	return itemUniqueId and TradingHouse.buyingData["buyingTable"][Id64ToString(itemUniqueId)]
end

local function GetPurchaseText(purchase, itemLink)
	local buyPrice, buyPricePerUnit = purchase["buyPrice"], purchase["buyPricePerUnit"]
	local text = "* "..GetString(KELA_TRADING_BOUGHT)..colors.COLOR_WHITE:Colorize(GetDateStringFromTimestamp(purchase["buyingTimeStamp"]))
		..GetString(KELA_TRADING_BOUGHT_FOR)..colors.COLOR_WHITE:Colorize(KelaPadUI.LocalizedFormatNumber(buyPrice)..zo_iconFormat(GetCurrencyGamepadIcon(CURT_MONEY), 20, 20))
		.." ("..KelaPadUI.LocalizedFormatNumber(buyPrice / buyPricePerUnit).."*"..KelaPadUI.LocalizedFormatNumber(buyPricePerUnit)..")"
	local guildName = purchase["guildName"]
	if guildName ~= "" then
		text = text.." "..zo_strformat(KELA_TRADING_IN_GUILD, TradingHouse.GetGuildColor(guildName):Colorize(guildName))
	end
	local displayQuality = purchase["displayQuality"]
	local itemType = GetItemLinkItemType(itemLink)
	if displayQuality and (itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON) then
		text = text.." ("..GetItemQualityColor(displayQuality):Colorize(GetString("SI_ITEMDISPLAYQUALITY", displayQuality))..")"
	end
	return text
end

-- Layout helpers

-- Shows a control below another one, at its width less `inset` on each side.
local function PlaceBelow(control, lastControl, inset, offsetY)
	inset, offsetY = inset or 0, offsetY or 0
	control:ClearAnchors()
	control:SetAnchor(TOPLEFT, lastControl, BOTTOMLEFT, inset, offsetY)
	control:SetAnchor(TOPRIGHT, lastControl, BOTTOMRIGHT, -inset, offsetY)
	control:SetHidden(false)
	return control
end
TradingHouse.PlaceBelow = PlaceBelow

-- Adds a section with one line of text, below lastControl when there is one. The rest are AddLine's styles.
local function AddTextSection(tooltip, lastControl, offsetY, text, ...)
	local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection1"))
	section:AddLine(text, ...)
	tooltip:AddSection(section)
	if lastControl then
		PlaceBelow(section, lastControl, 0, offsetY)
	end
	return section
end
TradingHouse.AddTextSection = AddTextSection

-- Vertical breathing room added to every section break in the trading
-- tooltips, and above and below each ATT price graph.
local KPUI_SECTION_GAP = 12
local KPUI_GRAPH_GAP = 16
local KPUI_GRAPH_BOTTOM_GAP = 32

local function AddClearLine(tooltip, lastControl, offsetY)
	return AddTextSection(tooltip, lastControl, (offsetY or 0) + KPUI_SECTION_GAP, " ")
end
TradingHouse.AddClearLine = AddClearLine

-- The tables of each surface (trading, source, result, creation, enchanting, alchemy, provisioner),
-- created on first use.
local surfaceControls = {}

local function UseControl(surface, kind, tooltip)
	surfaceControls[surface] = surfaceControls[surface] or {}
	local control = surfaceControls[surface][kind]
	if not control then
		control = TradingHouse.CreateTable(kind, tooltip)
		surfaceControls[surface][kind] = control
	end
	control:SetHidden(false)
	return control
end
TradingHouse.UseControl = UseControl

-- Hides one kind of control of a surface, or all of them.
local function HideControls(surface, kind)
	for controlKind, control in pairs(surfaceControls[surface] or {}) do
		if not kind or kind == controlKind then
			control:SetHidden(true)
		end
	end
end
TradingHouse.HideControls = HideControls

-- Returns the last control, which is a spacer: the next section must not sit on the graph's last row.
local function SetGraph(control, lastControl, itemLink, prices, stackCount)
	if not control.object then
		control:SetHidden(true)
		return lastControl
	end
	PlaceBelow(control, lastControl, 10, KPUI_GRAPH_GAP)
	KelaPadUI.UpdateATTGraph(itemLink, control, prices)
	local vouchers = prices.ATT.Vouchers
	local graphBottom = control:Fill(prices.ATT, vouchers ~= 0 and vouchers or stackCount)
	if not control.kelaBottomGap then
		control.kelaBottomGap = WINDOW_MANAGER:CreateControl("$(parent)BottomGap", control, CT_CONTROL)
		control.kelaBottomGap:SetHeight(KPUI_GRAPH_BOTTOM_GAP)
	end
	return PlaceBelow(control.kelaBottomGap, graphBottom)
end

-- The part every price tooltip shares: price table, ATT graph, purchase note, previous listings and
-- prices in other qualities. Returns the last control and the deal text for the buy dialog.
-- options (all optional): scene, selectedData, stackCount, purchase, hasQuality
function TradingHouse.AddPriceSections(surface, tooltip, lastControl, itemLink, prices, options)
	local stackCount = options.stackCount or (options.selectedData and options.selectedData.stackCount) or 1
	local dealText
	HideControls(surface, "graph")
	if prices.hasPrice then
		local info = PlaceBelow(UseControl(surface, "info", tooltip), lastControl, 0, 15)
		lastControl, dealText = info:Fill(prices, options.scene, options.selectedData, stackCount)
		lastControl = AddClearLine(tooltip, lastControl)
		if ArkadiusTradeTools and IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_ATTINFO) then
			lastControl = SetGraph(UseControl(surface, "graph", tooltip), lastControl, itemLink, prices, stackCount)
		end
	else
		HideControls(surface, "info")
		lastControl = AddTextSection(tooltip, lastControl, 0, GetString(KELA_TRADING_TRADING_NOTINFO))
		lastControl = AddClearLine(tooltip, lastControl)
	end

	if options.purchase then
		lastControl = AddTextSection(tooltip, lastControl, 0, GetPurchaseText(options.purchase, itemLink), { fontSize = 20 })
	end

	local listings = KelaPadUI.GetItemLinkListingTable(itemLink)
	if next(listings) and IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_LISTINGS) then
		lastControl = UseControl(surface, "listings", tooltip):Fill(listings, lastControl)
		lastControl = AddClearLine(tooltip, lastControl, -15)
	else
		HideControls(surface, "listings")
	end

	local hasRows = false
	if options.hasQuality and IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_QUALITY) then
		local links = GetQualityLinks(itemLink)
		if next(links) then
			lastControl = AddClearLine(tooltip, lastControl, 15)
			lastControl, hasRows = UseControl(surface, "quality", tooltip):Fill(itemLink, links, lastControl)
		end
	end
	if hasRows then
		lastControl = AddClearLine(tooltip, lastControl, -15)
	else
		HideControls(surface, "quality")
	end
	return lastControl, dealText
end
