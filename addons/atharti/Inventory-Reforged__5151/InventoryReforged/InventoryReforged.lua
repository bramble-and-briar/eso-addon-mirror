InventoryReforged = {}
local IR = InventoryReforged
local EM = EVENT_MANAGER

IR.name = "InventoryReforged"
IR.cacheVersion = 0
IR.HEADER_TYPE = 1000

local HEADER_HEIGHT = 30

local MARKER = {
	collapsed = "EsoUI/Art/Buttons/plus_up.dds",
	collapsedOver = "EsoUI/Art/Buttons/plus_over.dds",
	expanded = "EsoUI/Art/Buttons/minus_up.dds",
	expandedOver = "EsoUI/Art/Buttons/minus_over.dds",
}

local defaultSV = {
	customOrder = {},
	disabled = {},
	collapsed = {},
	titleAlign = TEXT_ALIGN_CENTER,
	gridView = true,
	disabled = { LOCKED = true },
	altEdge = false,
}
IR.inventoryTypes = {
	[INVENTORY_BACKPACK] = true,
	[INVENTORY_BANK] = true,
	[INVENTORY_GUILD_BANK] = true,
	[INVENTORY_CRAFT_BAG] = true,
	[INVENTORY_HOUSE_BANK] = true,
	[INVENTORY_FURNITURE_VAULT] = true,
	[INVENTORY_VENGEANCE] = true,
}

local crafts = {
	SMITHING.deconstructionPanel.inventory,
	SMITHING.improvementPanel.inventory,
	UNIVERSAL_DECONSTRUCTION.deconstructionPanel.inventory,
}
local sortBars = {
	ZO_PlayerInventorySortBy,
	ZO_PlayerBankSortBy,
	ZO_HouseBankSortBy,
	ZO_GuildBankSortBy,
	ZO_CraftBagSortBy,
	ZO_BuyBackSortBy,
	ZO_VengeanceInventorySortBy,
	--ZO_FurnitureVaultSortBy,
}
local backpackLayouts = {
	BACKPACK_DEFAULT_LAYOUT_FRAGMENT,
	BACKPACK_MENU_BAR_LAYOUT_FRAGMENT,
	BACKPACK_BANK_LAYOUT_FRAGMENT,
	BACKPACK_HOUSE_BANK_LAYOUT_FRAGMENT,
	BACKPACK_GUILD_BANK_LAYOUT_FRAGMENT,
	BACKPACK_TRADING_HOUSE_LAYOUT_FRAGMENT,
	BACKPACK_MAIL_LAYOUT_FRAGMENT,
	BACKPACK_PLAYER_TRADE_LAYOUT_FRAGMENT,
	BACKPACK_STORE_LAYOUT_FRAGMENT,
	BACKPACK_FENCE_LAYOUT_FRAGMENT,
	BACKPACK_LAUNDER_LAYOUT_FRAGMENT,
}
local sortKeys = ZO_Inventory_GetDefaultHeaderSortKeys()
local groups = {}
local groupOrder = {}
local headerCache = {}
local headerCount = 0

function IR.UpdateMarker(row, hovered)
	local texture
	if row.isCollapsed then
		texture = hovered and MARKER.collapsedOver or MARKER.collapsed
	else
		texture = hovered and MARKER.expandedOver or MARKER.expanded
	end
	if row.markerTexture ~= texture then
		row.markerTexture = texture
		row.marker:SetTexture(texture)
	end
end

function IR.SetupHeader(row, data)
	row.categoryKey = data.IR_key
	row.isCollapsed = IR.SV.collapsed[data.IR_key] == true
	row.label:SetText(data.IR_title)
	row.label:SetHorizontalAlignment(IR.SV.titleAlign)
	IR.UpdateMarker(row, false)
end

function IR.AddHeaderType(list)
	headerCache[list] = {}
	ZO_ScrollList_AddDataType(list, IR.HEADER_TYPE, "", HEADER_HEIGHT, IR.SetupHeader)
	list.dataTypes[IR.HEADER_TYPE].pool:SetFactory(function()
		headerCount = headerCount + 1
		local name = "InventoryReforgedHeader" .. headerCount
		local row = WINDOW_MANAGER:CreateControl(name, list.contents, CT_CONTROL)
		row:SetDimensions(520, HEADER_HEIGHT)
		row:SetMouseEnabled(true)

		row.marker = WINDOW_MANAGER:CreateControl(name .. "Marker", row, CT_TEXTURE)
		row.marker:SetDimensions(24, 24)
		row.marker:SetAnchor(CENTER, row, LEFT, 34, 0)

		row.label = WINDOW_MANAGER:CreateControl(name .. "Name", row, CT_LABEL)
		row.label:SetFont("ZoFontWinH4")
		row.label:SetColor(1, 1, 1, 1)
		row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
		row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		row.label:SetAnchor(TOPLEFT, row, TOPLEFT, 58, 0)
		row.label:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -10, 0)

		local status = WINDOW_MANAGER:CreateControl(name .. "Status", row, CT_CONTROL)
		status:SetHidden(true)
		WINDOW_MANAGER:CreateControlFromVirtual(name .. "StatusTexture", status, "ZO_MultiIcon")

		row:SetHandler("OnMouseEnter", function(self) IR.UpdateMarker(self, true) end)
		row:SetHandler("OnMouseExit", function(self) IR.UpdateMarker(self, false) end)
		row:SetHandler("OnMouseUp", function(self, button, upInside)
			if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
				IR.SV.collapsed[self.categoryKey] = not self.isCollapsed or nil
				IR.Refresh()
			end
		end)
		return row
	end)
end

function IR.BuildScrollData(list, scrollData)
	local cache = headerCache[list]
	local count = 0
	ZO_ClearTable(groups)
	for i = 1, #scrollData do
		local entry = scrollData[i]
		local data = entry.data
		if entry.typeId ~= IR.HEADER_TYPE then
			IR.Categorize(data)
			if not IR.SV.collapsed[data.IR_key] then
				count = count + 1
				scrollData[count] = entry
			end
		end
		groups[data.IR_key] = data
	end
	for i = #scrollData, count + 1, -1 do scrollData[i] = nil end
	local itemCount = count
	ZO_ClearNumericallyIndexedTable(groupOrder)
	for key, data in pairs(groups) do
		local header = cache[key]
		if not header then
			header = ZO_ScrollList_CreateDataEntry(IR.HEADER_TYPE, { IR_key = key, IR_isHeader = true })
			cache[key] = header
		end
		header.data.IR_pos, header.data.IR_title = data.IR_pos, data.IR_title
		groups[key] = header.data
		groupOrder[#groupOrder + 1] = header.data
		count = count + 1
		scrollData[count] = header
	end
	table.sort(groupOrder, IR.CompareGroups)
	for i = 1, #groupOrder do groupOrder[i].IR_rank = i * 2 end
	for i = 1, itemCount do
		local data = scrollData[i].data
		data.IR_rank = groups[data.IR_key].IR_rank + 1
	end
end

function IR.CompareGroups(a, b)
	if a.IR_pos ~= b.IR_pos then return a.IR_pos < b.IR_pos end
	return a.IR_title < b.IR_title
end

function IR.Compare(a, b, sortKey, sortOrder)
	if sortKeys[sortKey] then return ZO_TableOrderingFunction(a, b, sortKey, sortKeys, sortOrder) end
	return a.name < b.name
end

function IR.Refresh(rematch)
	if rematch then IR.cacheVersion = IR.cacheVersion + 1 end
	for inventoryType in pairs(IR.inventoryTypes) do PLAYER_INVENTORY:UpdateList(inventoryType) end
	for _, craft in ipairs(crafts) do craft:HandleDirtyEvent() end
end

function IR.HideSortBars()
	for _, sortBar in ipairs(sortBars) do sortBar:SetHidden(true) end
end

function IR.OnArmoryChanged()
	IR.UpdateBuildNames()
	IR.Refresh(true)
end

function IR.Setup()
	for inventoryType in pairs(IR.inventoryTypes) do
		local inventory = PLAYER_INVENTORY.inventories[inventoryType]
		inventory.IR_sortFn = function(left, right)
			local a, b = left.data, right.data
			if a.IR_rank ~= b.IR_rank then return a.IR_rank < b.IR_rank end
			return IR.Compare(a, b, inventory.currentSortKey, inventory.currentSortOrder)
		end
		IR.AddHeaderType(inventory.listView)
	end
	for _, craft in ipairs(crafts) do
		craft.IR_sortFn = function(left, right)
			local a, b = left.data, right.data
			if a.IR_rank ~= b.IR_rank then return a.IR_rank < b.IR_rank end
			return IR.Compare(a, b, craft.sortKey, craft.sortOrder)
		end
		IR.AddHeaderType(craft.list)
		table.insert(sortBars, craft.control:GetNamedChild("SortBy"))
		ZO_PreHook(craft, "SortData", function(self)
			self.sortFunction = self.IR_sortFn
			IR.BuildScrollData(self.list, ZO_ScrollList_GetDataList(self.list))
		end)
	end

	ZO_PreHook(PLAYER_INVENTORY, "ApplySort", function(self, inventoryType)
		local resolved = self.inventories[inventoryType] and inventoryType or self.selectedTabType
		if not IR.inventoryTypes[resolved] then return end
		local inventory = self.inventories[resolved]
		inventory.sortFn = inventory.IR_sortFn
		IR.BuildScrollData(inventory.listView, ZO_ScrollList_GetDataList(inventory.listView))
	end)
	ZO_PreHook(PLAYER_INVENTORY, "RefreshBackpackWithFenceData", function(self, callback)
		if not callback then return end
		ZO_ScrollList_RefreshVisible(self.inventories[INVENTORY_BACKPACK].listView, nil, function(control, data, list)
			if not data.IR_isHeader then callback(control, data, list) end
		end)
		return true
	end)
	SecurePostHook(PLAYER_INVENTORY, "ClearNewStatusOnItemsThePlayerHasSeen", function(self, inventoryType)
		self.isListDirty[inventoryType] = true
	end)
	SHARED_INVENTORY:RegisterCallback("SlotUpdated", function(bagId, slotIndex, slotData) slotData.IR_version = nil end)
	EM:RegisterForEvent(IR.name, EVENT_ARMORY_BUILDS_FULL_UPDATE, IR.OnArmoryChanged)
	EM:RegisterForEvent(IR.name, EVENT_ARMORY_BUILD_UPDATED, IR.OnArmoryChanged)
	EM:RegisterForEvent(IR.name, EVENT_ARMORY_BUILD_SAVE_RESPONSE, IR.OnArmoryChanged)

	for _, sortBar in ipairs(sortBars) do sortBar:SetHeight(0) end
	IR.HideSortBars()
	SecurePostHook(PLAYER_INVENTORY, "UpdateList", IR.HideSortBars)
	local improvement = SMITHING.improvementPanel.inventory
	improvement.list:ClearAnchors()
	improvement.list:SetAnchor(TOPRIGHT, improvement.control:GetNamedChild("SortBy"), BOTTOMRIGHT, 0, 2)
	improvement.list:SetAnchor(BOTTOMRIGHT)
	for _, fragment in ipairs(backpackLayouts) do
		fragment.layoutData.backpackOffsetY = fragment.layoutData.sortByOffsetY
	end
end

function IR.OnAddOnLoaded(_, addonName)
	if addonName ~= IR.name then return end
	EM:UnregisterForEvent(IR.name, EVENT_ADD_ON_LOADED)

	IR.SV = ZO_SavedVars:NewAccountWide("InventoryReforged_SV", 2, nil, defaultSV)
	IR.InitRules()
	IR.UpdateOrder()
	IR.Setup()
	if IR.SV.gridView then IR.InitGrid() end
	IR.InitSettings()
end

EM:RegisterForEvent(IR.name, EVENT_ADD_ON_LOADED, IR.OnAddOnLoaded)