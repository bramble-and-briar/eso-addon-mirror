-- KelaPadUI trading-house and crafting-station hooks.

local KelaPadUI = KelaPadUI

local TradingHouse = KelaPadUI.TradingHouse
local colors = KelaPadUI.Const.Colors
local HideControls = TradingHouse.HideControls
local LayoutStationPrices = TradingHouse.LayoutStationPrices
local IsKPUITradingHouseSettingEnabled = TradingHouse.IsKPUITradingHouseSettingEnabled

local function IsCraftingEnabled()
	return IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_CRAFTING)
end

-- The price tooltip beside the game's own

local function HidePrices()
	KelaPadUI.GamepadTooltips:HideTooltip(KelaPadUI.TooltipType.TRADING)
end

-- How far the prices sit from the left tooltip, where it is not 5.
local SCENE_OFFSET_X = { GAMEPAD_ENCHANTING_EXTRACTION = 7, GAMEPAD_SMITHING_EXTRACTION = 7 }

-- Shows an item's prices to the right of the left tooltip. `options` are LayoutTradingTooltip's, for
-- another place.
local function ShowPrices(sceneName, itemLink, data, itemUniqueId, options)
	options = options or { parentControl = GAMEPAD_TOOLTIPS:GetTooltipInfo(GAMEPAD_LEFT_TOOLTIP).bgControl, offsetX = SCENE_OFFSET_X[sceneName] or 5 }
	options.itemUniqueId = itemUniqueId
	KelaPadUI.GamepadTooltips:ClearTooltip(KelaPadUI.TooltipType.TRADING)
	KelaPadUI.GamepadTooltips:LayoutTradingTooltip(KelaPadUI.TooltipType.TRADING, sceneName, itemLink, data, options)
end

-- The same for the item in a bag slot; hides the prices when nothing is selected.
local function ShowBagItemPrices(sceneName, data)
	if data and data.bagId and data.slotIndex then
		ShowPrices(sceneName, GetItemLink(data.bagId, data.slotIndex), data, GetItemUniqueId(data.bagId, data.slotIndex))
	else
		HidePrices()
	end
end

-- Crafting stations

-- Gives a crafting tooltip the add-on's tooltip styles.
local function SetTooltipStyles(craftingTooltip)
	craftingTooltip.tip.styleNamespace = ZO_TOOLTIP_STYLES
	craftingTooltip.tip:SetStyles(craftingTooltip.tip:GetStyle("tooltip"))
end

-- The price tooltip beside each station's result, by surface.
local stationTooltips = {}

local function HideStationPrices(surface)
	stationTooltips[surface].tip:ClearLines()
	stationTooltips[surface]:SetHidden(true)
	HideControls(surface)
end

-- Sets a station up on its first use, and returns whether that was now.
local function SetUpStation(surface, resultTooltip, creationScene)
	if stationTooltips[surface] then
		return false
	end
	SetTooltipStyles(resultTooltip)
	-- The template sets the tooltip up. Never do it a second time: the tooltip would then share the game's
	-- section pools, and clearing it would empty every other tooltip.
	local priceTooltip = CreateControlFromVirtual("$(parent)TradingTip", resultTooltip, "ZO_CraftingTooltip_Gamepad")
	priceTooltip:SetHidden(true)
	-- The template's height limit is for a tooltip above an ingredients bar; this one fits all stations.
	local function LimitHeight()
		ZO_GamepadSmithingImprovement_TooltipScreenResizeHandler(priceTooltip)
		priceTooltip.forceResizeUpdate = true
	end
	LimitHeight()
	priceTooltip:UnregisterForEvent(EVENT_SCREEN_RESIZED)
	priceTooltip:RegisterForEvent(EVENT_SCREEN_RESIZED, LimitHeight)
	stationTooltips[surface] = priceTooltip
	creationScene:RegisterCallback("StateChange", function(oldState, newState)
		if newState == SCENE_HIDDEN then
			HideStationPrices(surface)
		end
	end)
	return true
end

local function ShowStationPrices(surface, itemLink, options)
	LayoutStationPrices(surface, stationTooltips[surface], itemLink, options)
	stationTooltips[surface]:SetHidden(false)
end

local function Reanchor(control, ...)
	control:ClearAnchors()
	control:SetAnchor(...)
end

function KelaPadUI.SetupCraftingStation()
	-- Every hook below is a SecurePostHook: the game lays out its own tooltip first, and this
	-- adds the trading information beside it. A tooltip style or scene callback that needs
	-- setting up is set up on the first call, and that call lays the tooltip out again so the
	-- first one already has the new style. Nothing here replaces a base-game method.

	-- Alchemy
	SecurePostHook(ZO_GamepadAlchemy, "UpdateTooltip", function(control)
		local ingredientsBar = control.control:GetNamedChild("SlotContainer")
		if SetUpStation("alchemy", control.tooltip, GAMEPAD_ALCHEMY_CREATION_SCENE) then
			Reanchor(ingredientsBar, BOTTOM, GuiRoot, BOTTOMLEFT, ZO_GAMEPAD_PROVISIONER_INGREDIENTS_BAR_OFFSET_X, ZO_GAMEPAD_CRAFTING_UTILS_FLOATING_BOTTOM_OFFSET + 30)
			Reanchor(control.tooltip, BOTTOM, ingredientsBar, TOP, 0, -25)
			Reanchor(stationTooltips.alchemy, BOTTOMLEFT, control.tooltip, BOTTOMRIGHT, 38)
			control:UpdateTooltip()
			return
		end
		if not control:IsCraftable() then
			HideStationPrices("alchemy")
			return
		end
		local itemLink, prospectiveAlchemyResult
		if IsCraftingEnabled() then
			itemLink, prospectiveAlchemyResult = GetAlchemyResultingItemLink(control:GetAllCraftingBagAndSlots())
		end
		if itemLink and prospectiveAlchemyResult > 1 then
			Reanchor(control.tooltip, BOTTOM, ingredientsBar, TOP, -254, -25)
			ShowStationPrices("alchemy", itemLink, { stackCount = GetMaxIterationsPossibleForAlchemyItem(control:GetAllCraftingBagAndSlots()) })
		else
			Reanchor(control.tooltip, BOTTOM, ingredientsBar, TOP, 0, -25)
			HideStationPrices("alchemy")
		end
	end)

	-- Enchanting. The item selected in extraction mode gets the left tooltip with its trading information.
	local function OnEnchantingExtractionSelected(list, selectedData)
		if selectedData and selectedData.bagId and selectedData.slotIndex then
			local SHOW_COMBINED_COUNT = true
			GAMEPAD_TOOLTIPS:LayoutBagItem(GAMEPAD_LEFT_TOOLTIP, selectedData.bagId, selectedData.slotIndex, SHOW_COMBINED_COUNT)
		else
			GAMEPAD_TOOLTIPS:ClearLines(GAMEPAD_LEFT_TOOLTIP)
		end
		ShowBagItemPrices("GAMEPAD_ENCHANTING_EXTRACTION", IsCraftingEnabled() and selectedData)
	end

	SecurePostHook(ZO_GamepadEnchanting, "UpdateTooltip", function(control)
		local ingredientsBar = control.control:GetNamedChild("RuneSlotContainer")
		if SetUpStation("enchanting", control.resultTooltip, GAMEPAD_ENCHANTING_CREATION_SCENE) then
			Reanchor(ingredientsBar, BOTTOM, GuiRoot, BOTTOMLEFT, ZO_GAMEPAD_PROVISIONER_INGREDIENTS_BAR_OFFSET_X, ZO_GAMEPAD_CRAFTING_UTILS_FLOATING_BOTTOM_OFFSET + 30)
			Reanchor(stationTooltips.enchanting, BOTTOMLEFT, control.resultTooltip, BOTTOMRIGHT, 38)
			GAMEPAD_ENCHANTING_EXTRACTION_SCENE:RegisterCallback("StateChange", function(oldState, newState)
				local list = control.inventory.list
				if newState == SCENE_SHOWING then
					list:SetOnSelectedDataChangedCallback(OnEnchantingExtractionSelected)
					OnEnchantingExtractionSelected(list, list:GetSelectedData())
				elseif newState == SCENE_HIDDEN then
					list:RemoveOnSelectedDataChangedCallback(OnEnchantingExtractionSelected)
					HidePrices()
				end
			end)
			control:UpdateTooltip()
			return
		end
		local isEnabled = IsCraftingEnabled()
		Reanchor(control.resultTooltip, BOTTOM, ingredientsBar, TOP, isEnabled and -254 or 0, -25)
		Reanchor(control.extractionSlotContainer, CENTER, GuiRoot, CENTER, isEnabled and 740 or 370, 300)
		if isEnabled and control:IsCraftable() then
			ShowStationPrices("enchanting", GetEnchantingResultingItemLink(control:GetAllCraftingBagAndSlots()),
				{ stackCount = GetMaxIterationsPossibleForEnchantingItem(control:GetAllCraftingBagAndSlots()) })
		elseif control:IsExtractable() and control.extractionSlot:HasOneItem() then
			-- The game shows the extraction item here; this add-on shows it in the left tooltip instead.
			control.resultTooltip:SetHidden(true)
		else
			HideStationPrices("enchanting")
		end
	end)

	-- Provisioning. Recipe mode is also embedded in the alchemy station through the creation scene.
	-- The root scene is not shown there, so the creation scene cleans up instead.
	SecurePostHook(ZO_GamepadProvisioner, "RefreshRecipeDetails", function(control, selectedData)
		if SetUpStation("provisioner", control.resultTooltip, GAMEPAD_PROVISIONER_CREATION_SCENE) then
			Reanchor(stationTooltips.provisioner, BOTTOMLEFT, control.resultTooltip, BOTTOMRIGHT, 26)
			control:RefreshRecipeDetails(selectedData)
			return
		end
		-- RefreshRecipeDetails(nil) is the close/clear path. Do not re-anchor the
		-- tooltip or ingredients bar while the scene is tearing down.
		if not selectedData then
			HideStationPrices("provisioner")
			return
		end
		local isEnabled = IsCraftingEnabled()
		local ingredientsBar = control.control:GetNamedChild("IngredientsBar")
		Reanchor(ingredientsBar, BOTTOM, GuiRoot, BOTTOMLEFT, ZO_GAMEPAD_PROVISIONER_INGREDIENTS_BAR_OFFSET_X, ZO_GAMEPAD_CRAFTING_UTILS_FLOATING_BOTTOM_OFFSET + 80)
		Reanchor(control.resultTooltip, BOTTOM, ingredientsBar, TOP, isEnabled and -248 or 0, -75)
		if isEnabled then
			local recipeListIndex, recipeIndex = selectedData.recipeListIndex, selectedData.recipeIndex
			ShowStationPrices("provisioner", GetRecipeResultItemLink(recipeListIndex, recipeIndex),
				{ icon = select(2, GetRecipeResultItemInfo(recipeListIndex, recipeIndex)), selectedData = selectedData })
		else
			HideStationPrices("provisioner")
		end
	end)

	-- Smithing creation
	SecurePostHook(ZO_GamepadSmithingCreation, "SetupResultTooltip", function(control, ...)
		if SetUpStation("creation", control.resultTooltip, GAMEPAD_SMITHING_CREATION_SCENE) then
			Reanchor(stationTooltips.creation, LEFT, control.resultTooltip, RIGHT, 26)
			control:SetupResultTooltip(...)
			return
		end
		if IsCraftingEnabled() then
			Reanchor(control.resultTooltip, CENTER, GuiRoot, CENTER, 0, 0)
			local itemLink = GetSmithingPatternResultLink(...)
			if itemLink ~= "" then
				ShowStationPrices("creation", itemLink, { hasQuality = true })
				return
			end
		else
			Reanchor(control.resultTooltip, CENTER, GuiRoot, LEFT, ZO_GAMEPAD_PANEL_FLOATING_CENTER_QUADRANT_1_SHOWN, ZO_GAMEPAD_PANEL_FLOATING_CENTER_OFFSET_Y)
		end
		HideStationPrices("creation")
	end)

	-- Smithing refinement and deconstruction. The game's own selection callback lays out the item in the
	-- left tooltip; this callback runs after it and adds the trading information.
	local function OnSmithingExtractionSelected(list, selectedData)
		ShowBagItemPrices("GAMEPAD_SMITHING_EXTRACTION", IsCraftingEnabled() and selectedData)
	end
	local isExtractionSceneSetUp = {}
	SecurePostHook(ZO_GamepadSmithingExtraction, "UpdateSelection", function(control)
		if IsCraftingEnabled() then
			Reanchor(control.slotContainer, CENTER, GuiRoot, CENTER, 740, 300)
		else
			Reanchor(control.slotContainer, BOTTOM, GuiRoot, BOTTOMLEFT, ZO_GAMEPAD_PANEL_FLOATING_CENTER_QUADRANT_1_2_SHOWN, ZO_GAMEPAD_CRAFTING_UTILS_FLOATING_BOTTOM_OFFSET)
		end
		for _, sceneName in ipairs({ "gamepad_smithing_deconstruct", "gamepad_smithing_refine" }) do
			if SCENE_MANAGER:IsShowing(sceneName) and not isExtractionSceneSetUp[sceneName] then
				isExtractionSceneSetUp[sceneName] = true
				control.slotContainer:GetNamedChild("ExtractionSlot"):GetNamedChild("Name"):SetFont("ZoFontGamepadCondensed34")
				SetTooltipStyles(control.tooltip)
				control.inventory.list:SetOnSelectedDataChangedCallback(OnSmithingExtractionSelected)
			end
		end
	end)
	-- The game shows the selected extraction item in this tooltip; it is shown in the left one instead.
	SecurePostHook(ZO_GamepadSmithingExtraction, "RefreshTooltip", function(control)
		control.tooltip:SetHidden(true)
	end)

	-- Smithing improvement
	local LayoutImprovement = KelaPadUI.TooltipLayouts.LayoutSmithingTradingTooltip
	local isImprovementSetUp = false
	SecurePostHook(ZO_GamepadSmithingImprovement, "UpdateSelection", function(control)
		if isImprovementSetUp then
			return
		end
		isImprovementSetUp = true
		SetTooltipStyles(control.sourceTooltip)
		SetTooltipStyles(control.resultTooltip)
		-- The game's own selection callback lays out the source item; this one runs after it
		-- and puts the trading version of the tooltip in its place.
		control.inventory.list:SetOnSelectedDataChangedCallback(function(list, selectedData)
			if selectedData and selectedData.bagId and selectedData.slotIndex then
				LayoutImprovement(control.sourceTooltip, selectedData.bagId, selectedData.slotIndex, nil, GetItemUniqueId(selectedData.bagId, selectedData.slotIndex), selectedData)
			end
		end)
		local toggleKeybind =
		{
			{
				alignment = KEYBIND_STRIP_ALIGN_CENTER,
				name = GetString(KELA_TRADING_VIEW_MODE),
				keybind = "UI_SHORTCUT_RIGHT_STICK",
				callback = function()
					local bagId, slotIndex
					if control.improvementSlot:HasItem() then
						bagId, slotIndex = control.improvementSlot:GetBagAndSlot()
					end
					KelaPadUI.SmithingImprovedTooltipType = 1 - KelaPadUI.SmithingImprovedTooltipType
					control:SetupResultTooltip(bagId, slotIndex, GetCraftingInteractionType())
				end,
			},
		}
		GAMEPAD_SMITHING_IMPROVEMENT_SCENE:RegisterCallback("StateChange", function(oldState, newState)
			if IsCraftingEnabled() then
				if newState == SCENE_SHOWING then
					KEYBIND_STRIP:AddKeybindButtonGroup(toggleKeybind)
				elseif newState == SCENE_HIDING then
					KEYBIND_STRIP:RemoveKeybindButtonGroup(toggleKeybind)
				end
			end
		end)
	end)
	SecurePostHook(ZO_GamepadSmithingImprovement, "SetupResultTooltip", function(control, resultBagId, resultSlotIndex, craftingSkillType)
		local selectedData = control.selectedItem
		local bagId, slotIndex
		if control.improvementSlot:HasItem() then
			bagId, slotIndex = control.improvementSlot:GetBagAndSlot()
		elseif selectedData then
			bagId, slotIndex = selectedData.bagId, selectedData.slotIndex
		end
		LayoutImprovement(control.sourceTooltip, bagId, slotIndex, nil, GetItemUniqueId(bagId, slotIndex), selectedData)
		LayoutImprovement(control.resultTooltip, resultBagId, resultSlotIndex, craftingSkillType, GetItemUniqueId(resultBagId, resultSlotIndex), selectedData)
	end)
end

-- Guild store

-- A label and value on the create-listing screen, created on first use; hidden without a value.
local listingRows = {}
local function AddListingLabel(row, name, point, font, color)
	local label = CreateControl("$(parent)"..name, row, CT_LABEL)
	label:SetFont(font)
	label:SetColor(color:UnpackRGBA())
	label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
	label:SetAnchor(point)
	return label
end
local function SetListingRow(name, container, offsetY, label, value)
	if value and not listingRows[name] then
		local newRow = CreateControl("$(parent)"..name, container, CT_CONTROL)
		newRow.label = AddListingLabel(newRow, "Label", LEFT, "ZoFontGamepad27", ZO_NORMAL_TEXT)
		newRow.label:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
		newRow.value = AddListingLabel(newRow, "Value", RIGHT, "ZoFontGamepad42", ZO_SELECTED_TEXT)
		listingRows[name] = newRow
	end
	local row = listingRows[name]
	if value then
		TradingHouse.PlaceBelow(row, container:GetNamedChild("Rail"), 0, offsetY)
		row.label:SetText(GetString(label))
		row.value:SetText(value)
	elseif row then
		row:SetHidden(true)
	end
end

-- The color of the profit on something bought for buyPrice.
local function GetProfitColor(profit, buyPrice)
	if profit >= buyPrice then
		return colors.COLOR_DEALGREAT
	elseif profit >= buyPrice * 0.3 then
		return colors.COLOR_DEALGOOD
	elseif profit >= 0 then
		return colors.COLOR_WHITE
	elseif profit >= -buyPrice * 0.2 then
		return colors.COLOR_DEALBAD
	end
	return colors.COLOR_DEALTERRIBLE
end

-- One of the guild store's confirmation dialogs, whose text depends on whether it is for a stack.
local function CreateConfirmDialog(title, stackText, singleText, buttons)
	return
	{
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
		title = { text = title },
		mainText =
		{
			text = function(dialog)
				return dialog.data.stackCount > 1 and stackText or singleText
			end,
		},
		buttons = buttons,
	}
end

local isGuildStoreSetUp = false
local function SetUpGuildStore()
	if isGuildStoreSetUp then
		return
	end
	isGuildStoreSetUp = true

	local function IsStoreEnabled()
		return IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_TRADINGHOUSE)
	end
	local function HideStorePrices()
		if IsStoreEnabled() then
			HidePrices()
		end
	end
	SecurePostHook(ZO_GamepadTradingHouse, "SetCurrentListObject", HideStorePrices)
	SecurePostHook(GAMEPAD_TRADING_HOUSE_SELL, "OnHiding", HideStorePrices)
	SecurePostHook(ZO_GamepadTradingHouse_CreateListing, "Hiding", HideStorePrices)

	SecurePostHook(GAMEPAD_TRADING_HOUSE_SELL, "UpdateItemSelectedTooltip", function(control, selectedData)
		if IsStoreEnabled() then
			if selectedData then
				local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(selectedData)
				ShowPrices("GAMEPAD_TRADING_HOUSE_SELL", GetItemLink(bagId, slotIndex), selectedData, GetItemUniqueId(bagId, slotIndex))
			else
				HidePrices()
			end
		end
	end)
	SecurePostHook(GAMEPAD_TRADING_HOUSE_LISTINGS, "UpdateItemSelectedTooltip", function(control, selectedData)
		if IsStoreEnabled() then
			if selectedData then
				ShowPrices("GAMEPAD_TRADING_HOUSE_LISTINGS", selectedData.itemLink, selectedData)
			else
				HidePrices()
			end
		end
	end)

	-- Search results: the deal and known-item filters are on the sticks.
	-- AppendKeybind adds to the focus areas' descriptors, so add the binds
	-- once; doing it per show grows the descriptors without limit.
	local NEXT_KNOWN_FILTER = { ALL = "UNKNOWN", UNKNOWN = "KNOWN", KNOWN = "ALL" }
	local browseKeybindsAdded = false
	SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "OnShowing", function(control)
		-- A new visit starts with fresh prices (ATT may have new sales).
		KelaPadUI.ClearSearchPriceCache()
		if browseKeybindsAdded then return end
		browseKeybindsAdded = true

		local function AddFilterKeybind(name, keybind, changeFilter)
			control:AddUniversalKeybind(
			{
				alignment = KEYBIND_STRIP_ALIGN_LEFT,
				name = name,
				keybind = keybind,
				ethereal = true,
				callback = function()
					changeFilter()
					control:Deactivate()
					control:FilterScrollList()
					ZO_SortFilterList.CommitScrollList(control)
					control:RefreshPagingControls()
					control:UpdateKeybinds()
					control:Activate()
				end,
			})
		end
		AddFilterKeybind("Name", "UI_SHORTCUT_RIGHT_STICK", function()
			KelaPadUI.CurrentEffectDealSelectionIndex = KelaPadUI.CurrentEffectDealSelectionIndex % 5 + 1
		end)
		AddFilterKeybind("Known Item Filter", "UI_SHORTCUT_LEFT_STICK", function()
			KelaPadUI.KnownItemFilter = NEXT_KNOWN_FILTER[KelaPadUI.KnownItemFilter]
		end)

		-- The core panel already has LT/RT; extend them to the other areas.
		local function AddTriggerKeybind(name, keybind, callback)
			local descriptor = { name = name, keybind = keybind, ethereal = true, callback = callback }
			if control.filtersFocalArea then control.filtersFocalArea:AppendKeybind(descriptor) end
			if control.headersFocalArea then control.headersFocalArea:AppendKeybind(descriptor) end
		end
		AddTriggerKeybind("Gamepad Interactive Sort Filter List Left Trigger", "UI_SHORTCUT_LEFT_TRIGGER", function() control:OnLeftTrigger() end)
		AddTriggerKeybind("Gamepad Interactive Sort Filter List Right Trigger", "UI_SHORTCUT_RIGHT_TRIGGER", function() control:OnRightTrigger() end)
	end)
	SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "UpdateItemSelectedTooltip", function(control, selectedData)
		if IsStoreEnabled() then
			if selectedData then
				local itemLink = selectedData.isGuildSpecificItem and GetGuildSpecificItemLink(selectedData.slotIndex) or selectedData.itemLink
				-- To the left of the results, or to the right when the UI scale leaves no room there.
				local isLeft = GetUICustomScale() > 0.8
				ShowPrices("GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS", itemLink, selectedData, nil,
					{ parentControl = control.control, isLeft = isLeft, offsetX = isLeft and 50 or 45 })
			else
				HidePrices()
			end
		end
	end)
	-- The browse results list. The game builds the page and its page controls first; these hooks
	-- change only what the add-on needs changed. The class is file-local in the base game, so the
	-- hooks go on the object. Nothing here replaces a base-game method.

	-- KNOWN / UNKNOWN for collectable items (motifs, books, recipes, set pieces,
	-- collectible containers); ALL for everything else.
	local function KelaGetItemKnownState(itemLink)
		local itemType = GetItemLinkItemType(itemLink)
		if IsItemLinkBook(itemLink) or IsItemLinkBookPartOfCollection(itemLink) then
			return IsItemLinkBookKnown(itemLink) and "KNOWN" or "UNKNOWN"
		elseif itemType == ITEMTYPE_RECIPE then
			return IsItemLinkRecipeKnown(itemLink) and "KNOWN" or "UNKNOWN"
		elseif IsItemLinkSetCollectionPiece(itemLink) then
			return IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(itemLink)) and "KNOWN" or "UNKNOWN"
		end
		local grantedCollectibleId = GetItemLinkContainerCollectibleId(itemLink)
		if grantedCollectibleId > 0 then
			if IsCollectibleOwnedByDefId(grantedCollectibleId) then
				return "KNOWN"
			elseif GetCollectibleCategoryType(grantedCollectibleId) == COLLECTIBLE_CATEGORY_TYPE_COMBINATION_FRAGMENT and not CanCombinationFragmentBeUnlocked(grantedCollectibleId) then
				return "KNOWN"
			end
			return "UNKNOWN"
		end
		return "ALL"
	end

	-- Whether a result passes the deal and known-item filters. The deal rating is cached; the
	-- row colour reads the same rating later.
	local function PassesBrowseFilters(itemData)
		local dealFilter = KelaPadUI.CurrentEffectDealSelectionIndex
		local passesDeal = dealFilter == 1
		if not passesDeal then
			local rating = KelaPadUI.GetSearchItemDeal(itemData)
			if dealFilter == 2 then
				passesDeal = rating == 0
			else
				passesDeal = rating >= dealFilter
			end
		end
		return passesDeal and (KelaPadUI.KnownItemFilter == "ALL" or KelaPadUI.KnownItemFilter == KelaGetItemKnownState(itemData.itemLink))
	end

	-- Page controls: the game enables the page buttons only while the list itself has focus.
	-- They stay usable from the headers, and the page counter and empty-list text say more.
	SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "RefreshPagingControls", function(control)
		if not IsKPUITradingHouseSettingEnabled() then
			return
		end
		local hasPrevious = TRADING_HOUSE_SEARCH:HasPreviousPage()
		local hasNext = TRADING_HOUSE_SEARCH:HasNextPage()
		control.footer.previousButton:SetEnabled(hasPrevious)
		control.footer.nextButton:SetEnabled(hasNext)
		local scrollData = ZO_ScrollList_GetDataList(control.list)
		if next(scrollData) == nil then
			if TRADING_HOUSE_SEARCH.numItemsOnPage ~= 0 then
				control:SetEmptyText(zo_strformat(GetString(KELA_TRADING_PAGER_EMPTY),
					colors.COLOR_WHITE:Colorize("0"),
					colors.COLOR_WHITE:Colorize(tostring(TRADING_HOUSE_SEARCH.numItemsOnPage))))
			end
		else
			control:SetEmptyText(GetString("SI_TRADINGHOUSESEARCHSTATE", 1))
		end
		if hasPrevious or hasNext then
			control.footer.pageNumberLabel:SetText(zo_strformat(GetString(KELA_TRADING_PAGER_STATUS),
				#scrollData, TRADING_HOUSE_SEARCH.numItemsOnPage,
				zo_strformat(SI_GAMEPAD_PAGED_LIST_PAGE_NUMBER, TRADING_HOUSE_SEARCH:GetPage() + 1)))
		end
	end)

	-- The deal and known-item filters: the game has put every result of the page in the list, and
	-- the ones that do not pass are taken out again (the list, the index-keyed result table, and
	-- the preview entries).
	SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "FilterScrollList", function(control)
		if not IsKPUITradingHouseSettingEnabled() or TRADING_HOUSE_SEARCH:ShouldShowGuildSpecificItems() then
			return
		end
		if KelaPadUI.CurrentEffectDealSelectionIndex ~= 1 or KelaPadUI.KnownItemFilter ~= "ALL" then
			local rejected = {}
			for _, itemData in pairs(control.searchResultItemDataList) do
				if not PassesBrowseFilters(itemData) then
					rejected[itemData] = true
				end
			end
			local scrollData = ZO_ScrollList_GetDataList(control.list)
			local kept = {}
			for _, dataEntry in ipairs(scrollData) do
				if not rejected[dataEntry.data] then
					kept[#kept + 1] = dataEntry
				end
			end
			ZO_ClearNumericallyIndexedTable(scrollData)
			for _, dataEntry in ipairs(kept) do
				scrollData[#scrollData + 1] = dataEntry
			end
			ZO_ClearNumericallyIndexedTable(control.previewListEntries)
			for index = 1, TRADING_HOUSE_SEARCH:GetNumItemsOnPage() do
				local itemData = control.searchResultItemDataList[index]
				if itemData then
					if rejected[itemData] then
						control.searchResultItemDataList[index] = nil
					elseif control:CanPreviewTradingHouseItem(itemData) then
						control.previewListEntries[#control.previewListEntries + 1] = index
					end
				end
			end
		end
		control:RefreshPagingControls()
		if TRADING_HOUSE_PREVIEW_GAMEPAD_SCENE:IsShowing() then
			control:UpdatePreviewForChangedData()
		end
	end)

	SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "FilterScrollList", function(control)
		if IsKPUITradingHouseSettingEnabled() then
			local function StickIcon(icon)
				return colors.COLOR_WHITE:Colorize(zo_iconFormat(icon, 44, 44)).." "
			end
			control.contentHeaderData.data1HeaderText = StickIcon(KelaPadUI.Const.stringDDS.leftStickXBOne)..GetString(KELA_TRADING_FILTER_KNOWN)..KelaPadUI.KnownItemFilter
			control.contentHeaderData.data2HeaderText = ""
			control.contentHeaderData.data3HeaderText = StickIcon(KelaPadUI.Const.stringDDS.rightStickXBOne)..TradingHouse.GetDealFilterText(KelaPadUI.CurrentEffectDealSelectionIndex)
			ZO_GamepadGenericHeader_RefreshData(control.contentHeader, control.contentHeaderData)
		end
	end)
	SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "SetupResultItemRow", function(_, control, itemData)
		if IsKPUITradingHouseSettingEnabled() then
			local _, priceColor = KelaPadUI.GetSearchItemDeal(itemData)
			control.unitPriceLabel:SetColor(priceColor:UnpackRGB())
		end
	end)

	-- Create listing: hooked on its class (global in the base game), not the
	-- TRADING_HOUSE_CREATE_LISTING_GAMEPAD object, so other add-ons' class
	-- hooks on the same methods still run.
	SecurePostHook(ZO_GamepadTradingHouse_CreateListing, "Showing", function(control)
		if IsKPUITradingHouseSettingEnabled() then
			local itemLink = GetItemLink(control.itemBag, control.itemIndex)
			if IsStoreEnabled() then
				ShowPrices("TRADING_HOUSE_CREATE_LISTING_GAMEPAD", itemLink, control.selectedData, GetItemUniqueId(control.itemBag, control.itemIndex))
			end
			-- Start from the recommended price.
			local price = KelaPadUI.GetDeal(KelaPadUI.GetItemPrices(itemLink), control.selectedData).price
			if price ~= 0 then
				control:SetListingPrice(math.ceil(price))
			end
		end
	end)
	SecurePostHook(ZO_GamepadTradingHouse_CreateListing, "SetListingPrice", function(control, price)
		if IsKPUITradingHouseSettingEnabled() then
			local listingFee, _, profit = GetTradingHousePostPriceInfo(price)
			control.validPrice = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) >= listingFee and price > 0 and price <= MAX_PLAYER_CURRENCY
			local errorColor = not control.validPrice and colors.COLOR_DEALTERRIBLE or nil

			local itemLink = GetItemLink(control.itemBag, control.itemIndex)
			local stackCount = control.selectedData and control.selectedData.stackCount or 1
			if GetItemLinkItemType(itemLink) == ITEMTYPE_MASTER_WRIT and ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales then
				stackCount = ArkadiusTradeTools.Modules.Sales:GetVoucherCount(itemLink)
			end
			local function PriceText(amount, color)
				return color:Colorize(ZO_CurrencyControl_FormatCurrencyAndAppendIcon(amount, true, CURT_MONEY, true))
			end
			local container = control.control:GetNamedChild("Mask"):GetNamedChild("Container")
			SetListingRow("KPUI_ListingPrice", container, -265, KELA_TRADING_SALE_PRICE,
				stackCount > 1 and PriceText(zo_roundToNearest(price / stackCount, 0.01), errorColor or colors.COLOR_WHITE))
			local purchase = TradingHouse.GetPurchase(GetItemUniqueId(control.itemBag, control.itemIndex))
			local buyPrice = purchase and purchase["buyPricePerUnit"] * stackCount
			SetListingRow("KPUI_ListingProfit", container, 95, KELA_TRADING_SALE_CLEARPROFIT,
				buyPrice and PriceText(profit - buyPrice, errorColor or GetProfitColor(profit - buyPrice, buyPrice)))
		end
	end)

	-- Sell/purchase confirmation dialogs.  These tables mirror current core
	-- because the confirmation actions are C API calls that cannot be hooked
	-- for history updates.  The display function remains core-owned and still
	-- supplies the narration/main-text parameters.  Guild-specific-item and
	-- display-error dialogs remain core-owned because they have no Kela
	-- history side effects. Keep these copies in sync with
	-- ZO_GamepadTradingHouse_Dialogs_DisplayConfirmationDialog.
	--
	-- No dialog hooks are installed here.  An earlier version pre-hooked
	-- ZO_GamepadTradingHouse_Dialogs_DisplayConfirmationDialog and
	-- post-hooked ZO_Dialogs_ShowDialog to decorate the confirmation data,
	-- but nothing captured that data any more, so the decoration was dead
	-- code that only risked tainting the dialog callstack.
	ESO_Dialogs["TRADING_HOUSE_CONFIRM_BUY_ITEM"] = CreateConfirmDialog(SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_DIALOG_TITLE,
		SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_MULTIPLE_DIALOG_TEXT, SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_DIALOG_TEXT,
		{
			{
				text = SI_TRADING_HOUSE_PURCHASE_ITEM_DIALOG_CONFIRM,
				callback = function(dialog)
					if IsKPUITradingHouseSettingEnabled() then
						local data = dialog.data
						KelaPadUI.AddToBuyingUniqueTable(data.uniqueId, data.itemName, data.price, data.pricePerUnit, data.listingIndex, data.displayQuality)
					end
					ConfirmPendingItemPurchase()
				end,
			},
			{
				text = SI_TRADING_HOUSE_PURCHASE_ITEM_DIALOG_CANCEL,
				callback = function(dialog)
					ClearPendingItemPurchase()
				end,
			},
		})

	local exitOnFinished = true
	local sellDialog = CreateConfirmDialog(SI_GAMEPAD_TRADING_HOUSE_CONFIRM_SELL_DIALOG_TITLE,
		SI_GAMEPAD_TRADING_HOUSE_CONFIRM_SELL_MULTIPLE_DIALOG_TEXT, SI_GAMEPAD_TRADING_HOUSE_CONFIRM_SELL_DIALOG_TEXT,
		{
			{
				text = SI_DIALOG_YES,
				callback = function(dialog)
					local stackCount, price, listingIndex = dialog.data.stackCount, dialog.data.price, dialog.data.listingIndex
					RequestPostItemOnTradingHouse(BAG_BACKPACK, listingIndex, stackCount, price)
					if IsKPUITradingHouseSettingEnabled() then
						KelaPadUI.AddToListingTable(BAG_BACKPACK, listingIndex, stackCount, price)
					end
					exitOnFinished = true
				end,
			},
			{
				text = SI_DIALOG_NO,
			},
		})
	sellDialog.setup = function()
		exitOnFinished = false
	end
	sellDialog.finishedCallback = function(dialog)
		if exitOnFinished then
			SCENE_MANAGER:HideCurrentScene()
		end
	end
	ESO_Dialogs["TRADING_HOUSE_CONFIRM_SELL_ITEM"] = sellDialog

	ESO_Dialogs["TRADING_HOUSE_CONFIRM_REMOVE_LISTING"] = CreateConfirmDialog(SI_GAMEPAD_TRADING_HOUSE_LISTING_REMOVE_DIALOG_TITLE,
		SI_GAMEPAD_TRADING_HOUSE_LISTING_REMOVE_MULTIPLE_DIALOG_TEXT, SI_GAMEPAD_TRADING_HOUSE_LISTING_REMOVE_DIALOG_TEXT,
		{
			{
				text = SI_DIALOG_REMOVE,
				callback = function(dialog)
					local data = dialog.data
					CancelTradingHouseListing(data.listingIndex)
					if IsKPUITradingHouseSettingEnabled() then
						KelaPadUI.RemoveFromListingTable(data.listingIndex, data.stackCount, data.price, data.timeRemaining)
					end
				end,
			},
			{
				text = SI_DIALOG_CANCEL,
			},
		})
end

-- Banks and vendors

-- Bank and guild bank share ZO_BankingCommon_Gamepad, so one set of hooks
-- serves both; whichever opens first installs them.
local areBankHooksInstalled = false
local function InstallBankHooks()
	if areBankHooksInstalled then return end
	areBankHooksInstalled = true
	local function LayoutBankPrices(inventoryData)
		if IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_BANK) then
			ShowBagItemPrices("ZO_BankingCommon_Gamepad", inventoryData)
		end
	end
	SecurePostHook(ZO_BankingCommon_Gamepad, "LayoutBankingEntryTooltip", function(control, inventoryData)
		LayoutBankPrices(inventoryData)
	end)
	-- After a category or guild change, show prices for whatever is now
	-- selected (or hide them when nothing is).
	local function RefreshBankPrices(control)
		LayoutBankPrices(control.GetTargetData and control:GetTargetData() or nil)
	end
	SecurePostHook(ZO_BankingCommon_Gamepad, "OnCategoryChanged", RefreshBankPrices)
	SecurePostHook(ZO_GuildBank_Gamepad, "ChangeGuildBank", RefreshBankPrices)
end

local areStoreHooksInstalled = false
local function InstallStoreHooks()
	if areStoreHooksInstalled then return end
	areStoreHooksInstalled = true
	local function HookStore(class, methodName, callback)
		SecurePostHook(class, methodName, function(control, data)
			if IsKPUITradingHouseSettingEnabled(KelaPadUI.Setting.PANEL_TRADE_TOOLTIP_STORE) then
				callback(data)
			end
		end)
	end
	HookStore(ZO_GamepadStoreBuy, "OnSelectedItemChanged", function(buyData)
		if buyData and buyData.itemLink then
			ShowPrices("ZO_GamepadStoreBuy", buyData.itemLink, buyData)
		end
	end)
	HookStore(ZO_GamepadStoreSell, "OnSelectedItemChanged", function(inventoryData)
		ShowBagItemPrices("ZO_GamepadStoreSell", inventoryData)
	end)
	HookStore(ZO_GamepadStoreBuyback, "OnSelectedItemChanged", function(buyBackData)
		if buyBackData then
			ShowPrices("ZO_GamepadStoreBuyback", GetBuybackItemLink(buyBackData.slotIndex), buyBackData)
		else
			HidePrices()
		end
	end)
	HookStore(ZO_GamepadStoreManager, "HideActiveComponent", HidePrices)
end

function KelaPadUI.SetupTradingHouse()
	if not TradingHouse.buyingData or not TradingHouse.listingData then
		return
	end
	SecurePostHook(ZO_GamepadTradingHouse, "OpenTradingHouse", SetUpGuildStore)
	SecurePostHook(ZO_GamepadBanking, "OnOpenBank", InstallBankHooks)
	local function InstallOnShowing(install)
		return function(control, oldState, newState)
			if newState == SCENE_SHOWING then
				install()
			end
		end
	end
	SecurePostHook(ZO_BankingCommon_Gamepad, "OnStateChanged", InstallOnShowing(InstallBankHooks))
	SecurePostHook(ZO_GamepadStoreManager, "OnStateChanged", InstallOnShowing(InstallStoreHooks))

	if ArkadiusTradeTools then
		-- The ATT analysis-period selector extends the core guild dialog.
		-- Without ATT, leave the core TRADING_HOUSE_CHANGE_ACTIVE_GUILD untouched.
		local function SetupTradingHouseGuildItem(control, data, ...)
			ZO_SharedGamepadEntry_OnSetup(control, data, ...)
			-- Guilds that have hired a trader get the guild trader icon.
			if data.hasTrader then
				control.statusIndicator:AddIcon("EsoUI/Art/Guild/Gamepad/gp_ownership_icon_guildTrader.dds")
			end
			if data.isCurrentGuild then
				control.statusIndicator:AddIcon("EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds")
			end
			if data.hasTrader or data.isCurrentGuild then
				control.statusIndicator:Show()
			end
		end
		local function GetGuildSelectionNarrationText(entryData, entryControl)
			return ZO_FormatRadioButtonNarrationText(entryData.text, entryData.isCurrentGuild)
		end
		local function SetupGuildSelectionDialog(dialog)
			local currentGuildId = GetSelectedTradingHouseGuildId()
			dialog.info.parametricList = {}
			local indexToSelect = nil
			for i = 1, GetNumGuilds() do
				local guildId = GetGuildId(i)
				local guildName = GetGuildName(guildId)
				local allianceId = GetGuildAlliance(guildId)
				local icon = ZO_GetLargeAllianceSymbolIcon(allianceId)
				local listItem = 
				{
					template = "ZO_GamepadSubMenuEntryWithStatusTemplate",
					templateData = 
					{
						 guildId = guildId,
						 guildName = guildName,
						 allianceId = allianceId,
						 hasTrader = GetGuildOwnedKioskInfo(guildId) ~= nil,
						 fontScaleOnSelection = false,
						 setup = SetupTradingHouseGuildItem,
						 isCurrentGuild = guildId == currentGuildId,
						 narrationText = GetGuildSelectionNarrationText,
					},
					icon = icon,
					text = guildName,
				}
				table.insert(dialog.info.parametricList, listItem)
				if guildId == currentGuildId then
					indexToSelect = i
				end
			end
			if IsKPUITradingHouseSettingEnabled() then
				dialog.info.blockDialogReleaseOnPress = true
				-- ATT analysis period
				local function setupRow (control, data, selected, reselectingDuringRebuild, enabled, active)
					ZO_SharedGamepadEntry_OnSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
					local label = control.label
					label:SetFont("ZoFontGamepad34")

					-- One selector for the session: a new one per row setup left an active
					-- selector registered with directional input when the row was rebuilt.
					if not KelaPadUI.selector then
						KelaPadUI.selector = ZO_CurrencySelector_Gamepad:New(CreateControlFromVirtual("KelaPeriodSelector", dialog, "ZO_GamepadCurrencySelectorTemplate"))
						KelaPadUI.selector:SetClampValues(true)
						KelaPadUI.selector:SetMaxValue(30)
					end
					-- The digits anchor to the selector's right edge and run leftward. Pin that
					-- edge to the row's right edge and show only the digits 30 needs: a new
					-- selector has all ten digits visible, which spilled over the row's label.
					KelaPadUI.selector.control:ClearAnchors()
					KelaPadUI.selector.control:SetAnchor(RIGHT, control, RIGHT, -20, 0)
					KelaPadUI.selector:UpdateDigitVisibility()
					KelaPadUI.selector.control:SetHidden(false)
					if not KelaPadUI.selectorActive then
						KelaPadUI.selector:SetValue(KelaPadUI.GetATTAnalysisPeriod())
					end
				end
				local function callbackRow(dialog)
					KelaPadUI.selector:SetValue(KelaPadUI.GetATTAnalysisPeriod())
					KelaPadUI.selector.control:SetHidden(false)
					local targetControl = dialog.entryList:GetTargetControl()
					KelaPadUI.selector:Activate()
					KelaPadUI.selectorActive = true
				end
				local KelaOptionsPeriod = 
				{
					template = "ZO_GamepadFullWidthLeftLabelEntryTemplate",
					header = GetString(KELA_MAINMENU_TITLE),
					headerTemplate = "ZO_GamepadMenuEntryFullWidthHeaderTemplate",
					templateData =
					{
						text = GetString(KELA_SETTINGS_TRADE_ATTGRAPH_PERIOD),
						setup = setupRow,
						callback = callbackRow,
						visible = function()
								return SCENE_MANAGER:GetCurrentScene():GetName() == "gamepad_trading_house"
							end,
					},
				}
				table.insert(dialog.info.parametricList, KelaOptionsPeriod)
			end
			dialog:setupFunc()
			if indexToSelect then
				dialog.entryList:SetSelectedIndexWithoutAnimation(indexToSelect)
			end
		end
		-- The selector exists once its row has been shown.
		local function KelaHideSelector()
			if KelaPadUI.selector then
				KelaPadUI.selector.control:SetHidden(true)
			end
		end
		local function KelaDeactivateSelector()
			if not KelaPadUI.selector then return end
			KelaPadUI.selector:SetValue(KelaPadUI.GetATTAnalysisPeriod())
			KelaPadUI.selector:Deactivate()
			KelaPadUI.selectorActive = false
		end
		local function KelaUpdateTradingHouseTooltip()
			if TRADING_HOUSE_GAMEPAD.currentListObject:GetTradingHouseMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then 
				GAMEPAD_TRADING_HOUSE_LISTINGS:UpdateItemSelectedTooltip(KelaPadUI.TradingHouseSelectedData)
			elseif TRADING_HOUSE_GAMEPAD.currentListObject:GetTradingHouseMode() == ZO_TRADING_HOUSE_MODE_SELL  then					
				GAMEPAD_TRADING_HOUSE_SELL:UpdateItemSelectedTooltip(KelaPadUI.TradingHouseSelectedData)
			end	
		end
		local noChoiceCallback = function(dialog)
			KelaDeactivateSelector()
			KelaHideSelector()
		end	
		ESO_Dialogs["TRADING_HOUSE_CHANGE_ACTIVE_GUILD"] =
		{
			gamepadInfo =
			{
				dialogType = GAMEPAD_DIALOGS.PARAMETRIC,
			},
			setup = SetupGuildSelectionDialog,
			blockDialogReleaseOnPress = IsKPUITradingHouseSettingEnabled() and true,
			title =
			{
				text = SI_GAMEPAD_TRADING_HOUSE_GUILD_SELECTION,
			},
			buttons =
			{
				[1] =
				{
					text = SI_GAMEPAD_SELECT_OPTION,
					callback = function(dialog)
						local data = dialog.entryList:GetTargetData()
						if IsKPUITradingHouseSettingEnabled() then
							if data.guildId then
								dialog.info.blockDialogReleaseOnPress = false
								-- Route through the selector manager so the choice is persisted.
								-- Calling SelectTradingHouseGuildId directly changes the active guild
								-- only until the trading-house scene is shown again, which resets it
								-- from the saved guild id.
								ZO_GUILD_SELECTOR_MANAGER:SetSelectedGuildStoreId(data.guildId)
								KelaHideSelector()
								zo_callLater(KelaUpdateTradingHouseTooltip, 150)
							else
								if KelaPadUI.selectorActive then
									local amount = KelaPadUI.selector:GetValue()
									if amount == 0 then amount = 1 end
									KelaPadUI.SetSetting(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_TRADE_ATT_PERIOD, amount, true)
									KelaDeactivateSelector()						
								elseif data and data.callback then
									data.callback(dialog)
								end					
							end
						else
							if data.guildId then
								ZO_GUILD_SELECTOR_MANAGER:SetSelectedGuildStoreId(data.guildId)
							end
						end
					end
				},

				[2] =
				{
					text = SI_DIALOG_EXIT,
					callback = function(dialog)
						if IsKPUITradingHouseSettingEnabled() then
							if KelaPadUI.selectorActive then
								KelaDeactivateSelector()
							else
								KelaHideSelector()
								dialog.info.blockDialogReleaseOnPress = false
							end	
							zo_callLater(KelaUpdateTradingHouseTooltip, 150)
						end
					end
				}
			},
			noChoiceCallback = noChoiceCallback,
		}
	end
end
