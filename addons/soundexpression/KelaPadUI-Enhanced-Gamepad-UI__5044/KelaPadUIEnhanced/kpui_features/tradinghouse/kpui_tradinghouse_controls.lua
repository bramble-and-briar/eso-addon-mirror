-- The tables in the trading tooltips. TABLES at the end lists each one's columns and what fills it; one
-- builder makes them all.

local KelaPadUI = KelaPadUI

local TradingHouse = KelaPadUI.TradingHouse
local colors = KelaPadUI.Const.Colors
local PlaceBelow = TradingHouse.PlaceBelow
local FormatNumber = KelaPadUI.LocalizedFormatNumber

-- The builder

local ROW_HEIGHT = 25
local TABLE_FONT = KelaPadUI.Const.TextStyles.Body.font

local function AddLabel(container, key, align, color)
	local label = CreateControl("$(parent)"..key, container, CT_LABEL)
	label:SetFont(TABLE_FONT)
	label:SetColor(color:UnpackRGBA())
	label:SetHorizontalAlignment(align)
	label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
	container.labels[key] = label
	return label
end

-- A control that holds one line of the table: `labels` has its labels by column key.
local function AddContainer(control, name, height)
	local container = CreateControl("$(parent)"..name, control, CT_CONTROL)
	container:SetHeight(height)
	container.labels = {}
	return container
end

local function AddDivider(container)
	local divider = CreateControlFromVirtual("$(parent)Divider", container, "ZO_GamepadHeaderHorizontalDivider")
	divider:SetDrawTier(DT_HIGH)
	return divider
end

local function SetTexts(container, texts)
	for key, text in pairs(texts) do
		container.labels[key]:SetText(text)
	end
end

-- The table's title on the left and a second one on the right.
local function AddTitle(container)
	for key, point in pairs({ Title = LEFT, TitleValue = RIGHT }) do
		local label = AddLabel(container, key, TEXT_ALIGN_LEFT, ZO_SELECTED_TEXT)
		label:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
		label:SetAnchor(point)
		-- Never empty: the column titles hang from both.
		label:SetText(" ")
	end
end

-- A label for each column. The first `columns.left` (one, unless it is given) follow each other from the
-- left edge, the rest from the right edge, `gap` apart. A `fill` column takes the space between the two.
local function AddColumns(container, columns, isHeader)
	local left = columns.left or 1
	local title, titleValue = container.labels.Title, container.labels.TitleValue
	local labels = {}
	for index, column in ipairs(columns) do
		local label = AddLabel(container, column.key, column.align or TEXT_ALIGN_RIGHT, (isHeader or column.isDim) and ZO_NORMAL_TEXT or ZO_SELECTED_TEXT)
		if column.width then
			label:SetWidth(column.width)
		end
		if isHeader then
			label:SetText(KelaPadUI.ResolveText(column.title))
		else
			-- A row is one line high: a long text ends in dots instead of running into the next row.
			label:SetMaxLineCount(1)
		end
		labels[index] = label
	end
	if title then
		labels[1]:SetAnchor(TOPLEFT, title, BOTTOMLEFT)
		labels[#labels]:SetAnchor(TOPRIGHT, titleValue, BOTTOMRIGHT)
	else
		labels[1]:SetAnchor(LEFT)
		labels[#labels]:SetAnchor(RIGHT)
	end
	for index = 2, left do
		labels[index]:SetAnchor(TOPLEFT, labels[index - 1], TOPRIGHT, columns[index].gap or 0, 0)
	end
	for index = #labels - 1, left, -1 do
		if index > left or columns[index].fill then
			labels[index]:SetAnchor(TOPRIGHT, labels[index + 1], TOPLEFT, -(columns[index].gap or 0), 0)
		end
	end
	if isHeader then
		local divider = AddDivider(container)
		divider:SetAnchor(TOPLEFT, labels[1], BOTTOMLEFT)
		divider:SetAnchor(TOPRIGHT, labels[#labels], BOTTOMRIGHT)
	end
end

-- Starts filling a table below another control.
local function BeginTable(control, lastControl, inset)
	control.rowCount = 0
	if control.title then
		lastControl = PlaceBelow(control.title, lastControl)
	end
	control.lastControl = PlaceBelow(control.header, lastControl, inset)
end

-- Puts the next row in the table and returns it.
local function AddRow(control, texts)
	control.rowCount = control.rowCount + 1
	local row = control.rows[control.rowCount]
	if not row then
		row = AddContainer(control, "Row"..control.rowCount, ROW_HEIGHT)
		AddColumns(row, control.definition.columns)
		control.rows[control.rowCount] = row
	end
	SetTexts(row, texts)
	control.lastControl = PlaceBelow(row, control.lastControl)
	return row
end

-- Makes a column as wide as its longest text; the columns to its left move with it.
local function FitColumn(control, key)
	local width = 0
	local containers = { control.header, unpack(control.rows, 1, control.rowCount) }
	for _, container in ipairs(containers) do
		local label = container.labels[key]
		width = zo_max(width, label:GetStringWidth(label:GetText()) / GetUIGlobalScale())
	end
	for _, container in ipairs(containers) do
		container.labels[key]:SetWidth(zo_ceil(width))
	end
end

-- Hides the rows not used this time and returns the footer, for the next control to go below.
local function EndTable(control)
	for index = control.rowCount + 1, #control.rows do
		control.rows[index]:SetHidden(true)
	end
	return PlaceBelow(control.footer, control.lastControl)
end

-- A row below the footer's line, one line of text high; `columns` are its own.
local function SetSummaryRow(control, index, columns, texts)
	local row = control.summary[index]
	if not row then
		row = AddContainer(control, "Summary"..index, 0)
		AddColumns(row, columns)
		row:SetHeight(row.labels[columns[1].key]:GetFontHeight())
		control.summary[index] = row
	end
	SetTexts(row, texts)
	return PlaceBelow(row, control.summary[index - 1] or control.footer.divider)
end

-- Main table: each source's prices, and the recommended ones below

local PRICE_WIDTH = 80
local SUMMARY_COLUMNS = { { key = "Label", isDim = true, width = 100 }, { key = "AVG", width = 100, gap = 10 } }
local MAIN_COLUMNS = { { key = "Label", title = KELA_TRADING_INDICATOR_SALES_OFFERS, align = TEXT_ALIGN_LEFT, isDim = true, fill = true } }
-- Adds a column for each source. Runs with the first table: Master Merchant can load after this file.
local function AddSourceColumns()
	local sources = { "ATT", "TTC" }
	if MasterMerchant then
		table.insert(sources, 1, "MM")
	end
	for _, id in ipairs(sources) do
		MAIN_COLUMNS[#MAIN_COLUMNS + 1] = { key = id, title = colors["COLOR_"..id]:Colorize(id), width = PRICE_WIDTH }
		SUMMARY_COLUMNS[#SUMMARY_COLUMNS + 1] = { key = id, width = PRICE_WIDTH }
	end
end

local function FillPrices(control, prices, currentScene, selectedData, stackCount)
	local att = prices.ATT
	local isMasterWrit = att.Vouchers ~= 0
	control.rowCount = 0
	control.lastControl = control.header

	local function Format(id, value)
		-- A Master Merchant figure of 0 is a value it does not have.
		if not prices[id].Available or (id == "MM" and value == 0) then
			return "N/A"
		end
		return FormatNumber(value)
	end
	-- The text of each source that has a column.
	local function GetSourceTexts(label, getText)
		local texts = { Label = label }
		for index = 2, #MAIN_COLUMNS do
			local id = MAIN_COLUMNS[index].key
			texts[id] = getText(id)
		end
		return texts
	end
	local function AddPrices(label, field)
		AddRow(control, GetSourceTexts(GetString(label), function(id) return Format(id, prices[id][field]) end))
	end

	if stackCount > 1 or isMasterWrit then
		AddPrices(KELA_TRADING_ENTRYCOUNT, "EntryCount")
	end
	AddPrices(isMasterWrit and KELA_TRADING_VOUCHERSCOUNT or KELA_TRADING_AMOUNTCOUNT, "AmountCount")
	AddPrices(KELA_TRADING_MINPRICE, "Min")
	AddPrices(KELA_TRADING_MAXPRICE, "Max")
	if isMasterWrit then
		-- Only ATT prices vouchers.
		AddRow(control, GetSourceTexts(GetString(KELA_TRADING_VOUCHERPRICE), function(id) return id == "ATT" and Format(id, att.Avg) or "N/A" end))
		AddRow(control, GetSourceTexts(GetString(KELA_TRADING_AVGPRICE_MASTERWRIT), function(id)
			return Format(id, prices[id].Avg * (id == "ATT" and att.Vouchers or 1))
		end))
	else
		AddPrices(KELA_TRADING_AVGPRICE, "Avg")
	end
	EndTable(control)

	local deal = KelaPadUI.GetDeal(prices, selectedData, currentScene, stackCount)
	-- The recommended prices for one, then for the stack or the writ.
	local function AddSummary(index, label, scale, average)
		local texts = GetSourceTexts(label, function(id) return colors["COLOR_"..id]:Colorize(Format(id, deal.suggested[id] * scale)) end)
		-- An average needs two sources with a price.
		texts.AVG = deal.count > 1 and FormatNumber(average).." ~" or "N/A"
		return SetSummaryRow(control, index, SUMMARY_COLUMNS, texts)
	end
	local lastControl = AddSummary(1, GetString(KELA_TRADING_RECOMENDEDPRICE_SYSTEM), 1, deal.average)
	if isMasterWrit or stackCount > 1 then
		lastControl = AddSummary(2, GetString(isMasterWrit and KELA_TRADING_TRADING_FORWRIT or KELA_TRADING_TRADING_FORLOT).."("..deal.scale..")", deal.scale, deal.price)
	elseif control.summary[2] then
		control.summary[2]:SetHidden(true)
	end

	-- The buy dialog repeats the rating of the result it is for.
	local dealText
	if currentScene == "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS" and deal.rating then
		dealText = deal.color:Colorize(GetString("KELA_TRADING_RESUMEPRICEDIALOG", deal.rating))..deal.suffix
	end
	return lastControl, dealText
end

-- ATT's sales graph with the guilds that sold the item

-- Dot drawing for Kela's own ATT graphs: same placement as ATT's AddDot, but
-- the current TTC and ATT suggested prices are drawn as wider markers on
-- either side of "now". Set on each Kela graph instance only, so ATT's own
-- sales graph keeps its drawing.
local function KelaAddGraphDot(graph, x, y, color)
	local drawAreaWidth, drawAreaHeight = graph.drawArea:GetDimensions()
	local left = drawAreaWidth / (graph.maxX - graph.minX) * (x - graph.minX)
	local right = -(drawAreaWidth - left - 2)
	local top = drawAreaHeight / (graph.maxY - graph.minY) * (graph.maxY - y)
	local bottom = -(drawAreaHeight - top - 2)

	-- Serves as the index for the current surface
	graph.numDots = graph.numDots + 1
	if graph.numDots > graph.numSurfaces then
		graph.drawArea:AddSurface(0.25, 0.75, 0.25, 0.75)
		graph.numSurfaces = graph.numSurfaces + 1
	else
		graph.drawArea:SetSurfaceHidden(graph.numDots, false)
	end
	graph.drawArea:SetColor(graph.numDots, color:UnpackRGBA())

	graph.drawArea:SetPixelRoundingEnabled(false)
	if x == GetTimeStamp() then
		if color == colors.COLOR_TTC then
			left, right, top, bottom = left - 8, right + 2, top - 1, bottom + 2
			graph.drawArea:SetPixelRoundingEnabled(true)
		elseif color == colors.COLOR_ATT then
			left, right, top, bottom = left - 2, right + 8, top - 1, bottom + 2
			graph.drawArea:SetPixelRoundingEnabled(true)
		end
	end
	graph.drawArea:SetInsets(graph.numDots, left - 2, right + 2, top - 2, bottom + 2)
end

local function AddGraph(control)
	control:SetHeight(150)
	control:SetDrawTier(DT_HIGH)
	if ArkadiusTradeTools and ArkadiusTradeToolsSalesGraph then
		local graph = CreateControlFromVirtual("$(parent)ATTGraph", control, "ArkadiusTradeToolsSalesGraph")
		graph:SetAnchorFill(control)
		graph:SetDrawTier(DT_LOW)
		control.object = graph.object
		if control.object then control.object.AddDot = KelaAddGraphDot end
	end
end

-- The guilds that sold the item, most sold first; one row of dashes when none did.
local function FillGuildSales(control, att, stackCount)
	stackCount = math.floor(stackCount)
	local isStack = stackCount > 1
	local hasSales = next(att.GuildsInfo) ~= nil
	BeginTable(control, control, -10)
	SetTexts(control.header, { AVGStack = isStack and GetString(KELA_TRADING_AVGPRICE_SHORT).." ("..(hasSales and stackCount or "-")..")" or "" })
	for guildName, sold in KelaPadUI.SortedPairs(att.GuildsInfo, function(t, a, b)
		if t[a] == t[b] then
			return a < b
		end
		return t[a] > t[b]
	end) do
		local price = math.floor(att.GuildsPrice[guildName])
		AddRow(control, {
			Guild = TradingHouse.GetGuildColor(guildName):Colorize(guildName),
			AVGStack = isStack and FormatNumber(price * stackCount) or "",
			AVG = FormatNumber(price),
			Sold = sold,
		})
	end
	if not hasSales then
		AddRow(control, { Guild = "-", AVGStack = isStack and "-" or "", AVG = "-", Sold = "-" })
	end
	return EndTable(control)
end

-- How the guilds do with a type of item

local function FillGuildStat(control, itemTradeCategory, lastControl)
	BeginTable(control, lastControl)
	-- One entry per guild, sorted by the profit ratio.
	local guilds = {}
	for guildName, stat in pairs(KelaPadUI.ATTGuildStat[itemTradeCategory]) do
		guilds[#guilds + 1] = { name = guildName, price = stat["price"], quantity = stat["quantity"], ratio = 1 - 100 / (stat["price"] / stat["quantity"]) }
	end
	table.sort(guilds, function(a, b)
		if a.ratio == b.ratio then
			return a.name < b.name
		end
		return a.ratio > b.ratio
	end)
	for _, guild in ipairs(guilds) do
		AddRow(control, {
			Guild = TradingHouse.GetGuildColor(guild.name):Colorize(guild.name),
			Quantity = guild.quantity,
			Price = guild.price,
			Ratio = FormatNumber(guild.ratio, 3),
		})
	end
	return EndTable(control)
end

-- The player's own listings of the item

local MAX_PREVIOUS_LISTINGS = 5

local function FillListings(control, listingItemsTable, lastControl)
	BeginTable(control, lastControl)
	local hasStack = false
	for listingTime, listing in KelaPadUI.SortedPairs(listingItemsTable, function(t, a, b) return a > b end) do
		-- How long it was listed, or has been until now.
		local period = listing["period"] or GetTimeStamp() - listingTime
		local periodText = period == 0 and "-" or zo_strformat(SI_TRADING_HOUSE_BROWSE_ITEM_REMAINING_TIME,
			ZO_FormatTime(period, TIME_FORMAT_STYLE_SHOW_LARGEST_UNIT, TIME_FORMAT_PRECISION_SECONDS, TIME_FORMAT_DIRECTION_DESCENDING))
		local price, stackCount = listing["desiredPrice"], listing["stackCount"]
		hasStack = hasStack or stackCount > 1
		AddRow(control, {
			Guild = TradingHouse.GetGuildColor(listing["guildName"]):Colorize(listing["guildName"]),
			Result = KelaPadUI.ListingResultIcons[listing["result"]] or "",
			Period = GetDateStringFromTimestamp(listingTime).." ("..periodText..")",
			PriceForOne = FormatNumber(price / stackCount),
			PriceForLot = stackCount > 1 and FormatNumber(price).." ("..stackCount..")" or "",
		})
		if control.rowCount == MAX_PREVIOUS_LISTINGS then break end
	end
	SetTexts(control.header, { Title = GetString(KELA_SETTING_TRADE_TOOLTIP_LISTINGS), PriceForLot = hasStack and GetString(KELA_TRADING_PRICEFORLOT) or "" })
	FitColumn(control, "PriceForLot")
	FitColumn(control, "PriceForOne")
	FitColumn(control, "Period")
	return EndTable(control)
end

-- Prices of other items: the item in its other qualities, and what a recipe or a raw material makes

-- These tables list these sources, one after the other.
local TABLE_PROVIDERS =
{
	{ id = "ATT", name = colors.COLOR_ATT:Colorize("Arkadius Trade Tools") },
	{ id = "TTC", name = colors.COLOR_TTC:Colorize("Tamriel Trade Centre") },
}

local PRICE_COLUMNS =
{
	Source = { key = "Source", title = KELA_TRADING_TRADESYSTEM, align = TEXT_ALIGN_LEFT },
	Lots = { key = "Lots", title = KELA_TRADING_LOTS, width = 40, gap = 3 },
	Amount = { key = "Amount", title = KELA_TRADING_GOODUNIT, width = 70, gap = 3 },
	Average = { key = "Average", title = KELA_TRADING_PRICEAVG, width = 65, gap = 3 },
	Recommended = { key = "Recommended", title = KELA_TRADING_PRICEREC, width = 70 },
}

-- One source's row; `color` is optional.
local function AddPriceRow(control, sourceName, info, color)
	local function Text(value)
		return color and color:Colorize(FormatNumber(value)) or FormatNumber(value)
	end
	return AddRow(control, {
		Source = sourceName,
		Recommended = Text(info.SuggestedPrice),
		Average = Text(info.Avg),
		Amount = Text(info.AmountCount),
		Lots = Text(info.EntryCount),
	})
end

-- links: the item in its other qualities, [quality] = link. Also returns whether any has a price.
local function FillQualities(control, itemLink, links, lastControl)
	-- What the item was before: its trait when it is transmuted, or its name when that differs.
	local normalLink = links[ITEM_QUALITY_NORMAL]
	local before = " "
	if normalLink and GetItemTraitInformationFromItemLink(itemLink) == ITEM_TRAIT_INFORMATION_RETRAITED then
		before = GetString(KELA_TRADING_BEFORETRANSMUTE)..GetString("SI_ITEMTRAITTYPE", (GetItemLinkTraitInfo(normalLink)))
	elseif normalLink and GetItemLinkName(itemLink) ~= GetItemLinkName(normalLink) then
		before = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(normalLink))
	end
	SetTexts(control.title, { Title = GetString(KELA_TRADING_INANOTHERQUALITY), TitleValue = colors.COLOR_POISON:Colorize(before) })
	BeginTable(control, lastControl)

	local pricesByQuality = {}
	for quality, link in pairs(links) do
		pricesByQuality[quality] = KelaPadUI.GetItemPrices(link)
	end
	local hasStack = false
	for _, provider in ipairs(TABLE_PROVIDERS) do
		local sourceName = provider.name
		for _, quality in ipairs(TradingHouse.ITEM_QUALITIES) do
			local info = pricesByQuality[quality] and pricesByQuality[quality][provider.id]
			if info and info.Avg ~= 0 then
				AddPriceRow(control, sourceName, info, GetItemQualityColor(GetItemLinkDisplayQuality(links[quality])))
				hasStack = hasStack or info.AmountCount ~= info.EntryCount
				sourceName = " "
			end
		end
	end
	-- The number of lots says something only when a lot held more than one.
	SetTexts(control.header, { Lots = hasStack and GetString(KELA_TRADING_LOTS) or "" })
	for index = 1, control.rowCount do
		control.rows[index].labels.Lots:SetHidden(not hasStack)
	end
	return EndTable(control), control.rowCount > 0
end

local function FillProduct(control, productLink, prices, lastControl)
	BeginTable(control, lastControl)
	SetTexts(control.header, {
		Title = TradingHouse.HasQualities(GetItemLinkItemType(productLink)) and " " or GetString(KELA_PRODUCT),
		TitleValue = GetItemQualityColor(GetItemLinkDisplayQuality(productLink)):Colorize(zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(productLink))),
	})
	for _, provider in ipairs(TABLE_PROVIDERS) do
		local info = prices[provider.id]
		if info.Avg ~= 0 then
			AddPriceRow(control, provider.name, info)
		end
	end
	return EndTable(control)
end

-- What a recipe or a master writ needs

local MAX_COMPONENTS = 7
local COMPONENT_COLUMNS =
{
	left = 2,
	{ key = "Owned", align = TEXT_ALIGN_LEFT, isDim = true, width = 40,
		title = zo_iconFormatInheritColor("EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_inventory.dds", 15, 15)
			..zo_iconFormatInheritColor("esoui/art/icons/servicemappins/servicepin_bank.dds", 15, 15) },
	{ key = "Item", title = KELA_TRADING_ITEM, align = TEXT_ALIGN_LEFT, isDim = true, gap = 3, fill = true },
	{ key = "ATT", title = GetString(KELA_TRADING_ITEM).."|cf58585ATT|r", width = 70 },
	{ key = "TTC", title = GetString(KELA_TRADING_ITEM).."|cf23d8eTTC|r", width = 75 },
}

-- components: { itemLink, quantity, price } each, price from ATT (see GetCurrentATTCraftingInfo)
local function FillComponents(control, components, lastControl)
	BeginTable(control, lastControl)
	SetTexts(control.header, { Title = GetString(SI_PROVISIONER_INGREDIENTS_HEADER) })
	local totalATT, totalTTC = 0, 0
	for index = 1, math.min(#components, MAX_COMPONENTS) do
		local component = components[index]
		local quantity = component.quantity
		local bagCount, bankCount, craftBagCount = GetItemLinkStacks(component.itemLink)
		local owned = bagCount + bankCount + craftBagCount
		local isShort = quantity > owned

		local infoTTC = TamrielTradeCentre and TamrielTradeCentrePrice and TamrielTradeCentrePrice:GetPriceInfo(component.itemLink)
		local priceTTC = infoTTC and infoTTC.Avg and infoTTC.Avg * quantity
		local priceATT = component.price and component.price * quantity
		totalTTC = totalTTC + (priceTTC or 0)
		totalATT = totalATT + (priceATT or 0)
		local row = AddRow(control, {
			Owned = (isShort and "|cDC8122" or "|cFFFFFF")..owned.."|r",
			Item = component.itemLink.." *"..quantity,
			TTC = priceTTC and FormatNumber(priceTTC) or "N/A",
			ATT = priceATT and FormatNumber(priceATT) or "N/A",
		})
		row.labels.Owned:SetFont(isShort and "ZoFontGamepad22" or TABLE_FONT)
	end
	local footer = EndTable(control)
	SetSummaryRow(control, 1, COMPONENT_COLUMNS, {
		Item = GetString(KELA_TRADING_SUMMARY)..":",
		TTC = "|cf23d8e"..FormatNumber(totalTTC).."|r",
		ATT = "|cf58585"..FormatNumber(totalATT).."|r",
	})
	return footer
end

-- Each kind of table: its columns from left to right, its header's height, and what fills it. `hasTitle`
-- puts a title line in the header; `titleHeight` puts it above, that high.
local TABLES =
{
	info = { columns = MAIN_COLUMNS, headerHeight = 37, Fill = FillPrices },
	graph = { headerHeight = 47, Setup = AddGraph, Fill = FillGuildSales, columns =
	{
		{ key = "Guild", title = KELA_TRADING_TRADING_GUILD, isDim = true },
		{ key = "AVGStack", width = 90 },
		{ key = "AVG", title = KELA_TRADING_AVGPRICE_SHORT, width = 80 },
		{ key = "Sold", title = KELA_TRADING_SOLD, width = 70 },
	} },
	listings = { headerHeight = 97, hasTitle = true, Fill = FillListings, columns =
	{
		-- The guild gets what the other columns, as wide as their texts, leave.
		{ key = "Guild", title = KELA_TRADING_TRADING_GUILD, align = TEXT_ALIGN_LEFT, fill = true, gap = 10 },
		{ key = "PriceForLot", gap = 10 },
		{ key = "PriceForOne", title = KELA_TRADING_PRICE_TITLE, gap = 10 },
		{ key = "Period", title = KELA_TRADING_PERIOD, gap = 5 },
		{ key = "Result", title = " ", align = TEXT_ALIGN_CENTER, width = 33 },
	} },
	quality = { headerHeight = 43, titleHeight = 10, Fill = FillQualities, columns =
		{ PRICE_COLUMNS.Source, PRICE_COLUMNS.Lots, PRICE_COLUMNS.Amount, PRICE_COLUMNS.Average, PRICE_COLUMNS.Recommended } },
	guildStat = { headerHeight = 44, Fill = FillGuildStat, columns =
	{
		{ key = "Guild", title = KELA_TRADING_TRADING_GUILD, isDim = true },
		{ key = "Quantity", title = KELA_TRADING_TRADING_QUANTITY, width = 100 },
		{ key = "Price", title = KELA_TRADING_PRICE_TITLE, width = 100 },
		{ key = "Ratio", title = KELA_TRADING_TRADING_PROFIT_COEF, width = 60 },
	} },
	product = { headerHeight = 97, hasTitle = true, Fill = FillProduct, columns =
		{ PRICE_COLUMNS.Source, PRICE_COLUMNS.Amount, PRICE_COLUMNS.Lots, PRICE_COLUMNS.Average, PRICE_COLUMNS.Recommended } },
	components = { headerHeight = 97, hasTitle = true, Fill = FillComponents, columns = COMPONENT_COLUMNS },
}

-- Creates a table of a kind in a tooltip; control:Fill(...) shows its data.
function TradingHouse.CreateTable(kind, tooltip)
	if #MAIN_COLUMNS == 1 then
		AddSourceColumns()
	end
	local definition = TABLES[kind]
	local control = CreateControl("$(parent)Kela"..kind, tooltip, CT_CONTROL)
	control.definition, control.Fill = definition, definition.Fill
	control.rows, control.summary = {}, {}
	if definition.Setup then
		definition.Setup(control)
	end
	if definition.titleHeight then
		control.title = AddContainer(control, "Title", definition.titleHeight)
		AddTitle(control.title)
	end
	control.header = AddContainer(control, "Header", definition.headerHeight)
	control.header:SetAnchor(LEFT)
	control.header:SetAnchor(RIGHT)
	if definition.hasTitle then
		AddTitle(control.header)
	end
	AddColumns(control.header, definition.columns, true)
	control.footer = AddContainer(control, "Footer", 10)
	control.footer.divider = AddDivider(control.footer)
	control.footer.divider:SetAnchor(LEFT)
	control.footer.divider:SetAnchor(RIGHT)
	return control
end
