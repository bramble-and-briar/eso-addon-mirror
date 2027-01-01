local IR = InventoryReforged

local SLOT_SIZE = 64
local SLOT_SPACING = 5
local ICON_SIZE = 40
local CORNER_SIZE = 22
local BACKGROUND = ZO_ColorDef:New(20 / 255, 20 / 255, 20 / 255, 1)
local HIGHLIGHT = ZO_ColorDef:New(96 / 255, 125 / 255, 139 / 255, 1)
local PLAIN_EDGE = ZO_ColorDef:New(80 / 255, 80 / 255, 80 / 255, 0.6)
local cornerIcons = { "TraitInfo", "SellInformation" }
local edgeColors = {}

local EDGE_TEXTURES = {
	default = "/esoui/art/market/market_highlightedge16.dds",
	alt = "/esoui/art/miscellaneous/borderedinsetselectiontransparent_white_edgefile.dds",
}

function IR.AnchorGridTooltip(tooltip, button, compareTooltip1, compareTooltip2)
	local row = button:GetParent()
	local _, _, _, _, offsetX = row:GetAnchor(0)
	tooltip:SetOwner(row, RIGHT, -5 - offsetX, 0)
	compareTooltip1:SetOwner(tooltip, TOPRIGHT, -10, 0)
	compareTooltip2:SetOwner(compareTooltip1, TOPRIGHT, -10, 0)
end

function IR.StyleGridSlot(row)
	row:SetDimensions(SLOT_SIZE, SLOT_SIZE)
	row:GetNamedChild("Name"):SetHidden(true)
	row:GetNamedChild("Highlight"):SetHidden(true)
	row:GetNamedChild("Bg"):SetAlpha(0)
	row.IR_sellPrice = row:GetNamedChild("SellPrice")

	local button = row:GetNamedChild("Button")
	button:SetDimensions(ICON_SIZE, ICON_SIZE)
	button:ClearAnchors()
	button:SetAnchor(CENTER)
	button.customTooltipAnchor = IR.AnchorGridTooltip

	local stack = row:GetNamedChild("ButtonStackCount")
	if stack then
		stack:SetParent(row)
		stack:ClearAnchors()
		stack:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -4, -1)
		stack:SetFont("$(BOLD_FONT)|15|outline")
		stack:SetAlpha(1)
		stack:SetStyleColor(0, 0, 0, 0.5)
	end

	local status = row:GetNamedChild("Status")
	status:SetDimensions(CORNER_SIZE, CORNER_SIZE)
	status:ClearAnchors()
	status:SetAnchor(TOPLEFT, row, TOPLEFT, 1, 1)
	status:SetMouseEnabled(false)
	status:GetNamedChild("Texture"):SetMouseEnabled(false)
	status:GetNamedChild("Texture"):SetDrawLevel(1)

	for _, name in ipairs(cornerIcons) do
		local icon = row:GetNamedChild(name)
		icon:SetDimensions(CORNER_SIZE, CORNER_SIZE)
		icon:ClearAnchors()
		icon:SetAnchor(TOPRIGHT)
		icon:SetMouseEnabled(false)
		icon:SetDrawLevel(1)
	end

	row.IR_backdrop = WINDOW_MANAGER:CreateControl("$(parent)Backdrop", row, CT_BACKDROP)
	row.IR_backdrop:SetAnchorFill()
	row.IR_backdrop:SetDrawTier(DT_LOW)
	row.IR_backdrop:SetCenterColor(0, 0, 0, 1)
	row.IR_backdrop:SetEdgeTexture(EDGE_TEXTURES[IR.SV.altEdge and "alt" or "default"], 128, 16, 16, 0)
end

function IR.ConvertToGrid(list, typeId, width, height, setup)
	local old = list.dataTypes[typeId]
	list.dataTypes[typeId] = nil
	ZO_ScrollList_AddControlOperation(list, typeId, nil, width, height, nil, setup, old.hideCallback, SLOT_SPACING, SLOT_SPACING, 0, old.selectable, false)
	local operation = list.dataTypes[typeId]
	operation.pool, operation.height, operation.selectSound = old.pool, old.height, old.selectSound
end

function IR.InitGrid()
	for quality = ITEM_DISPLAY_QUALITY_TRASH, ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE do
		local r, g, b = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality)
		if quality == ITEM_DISPLAY_QUALITY_TRASH then
			edgeColors[quality] = ZO_ColorDef:New(30 / 255, 30 / 255, 30 / 255, 0.6)
		elseif quality == ITEM_DISPLAY_QUALITY_NORMAL then
			edgeColors[quality] = PLAIN_EDGE
		else
			edgeColors[quality] = ZO_ColorDef:New(r, g, b, 0.6)
		end
	end

	for inventoryType in pairs(IR.inventoryTypes) do
		local inventory = PLAYER_INVENTORY.inventories[inventoryType]
		local list = inventory.listView
		local items = list.dataTypes[inventory.listDataType]
		local setup = items.setupCallback
		items.pool:SetCustomFactoryBehavior(IR.StyleGridSlot)
		IR.ConvertToGrid(list, inventory.listDataType, SLOT_SIZE, SLOT_SIZE, function(row, data, scrollList)
			setup(row, data, scrollList)
			row.IR_sellPrice:SetHidden(true)
			row.IR_backdrop:SetEdgeColor(edgeColors[data.displayQuality]:UnpackRGBA())
		end)
		IR.ConvertToGrid(list, IR.HEADER_TYPE, nil, list.dataTypes[IR.HEADER_TYPE].height, IR.SetupHeader)
	end

	IR.InitBuyBackGrid()
end

function IR.InitBuyBackGrid()
	local list = BUY_BACK_WINDOW and BUY_BACK_WINDOW.list
	local dataType = 1
	local items = list.dataTypes[dataType]
	if items.pool.customFactoryBehavior == IR.StyleGridSlot then return end

	local setup = items.setupCallback
	items.pool:SetCustomFactoryBehavior(IR.StyleGridSlot)
	IR.ConvertToGrid(list, dataType, SLOT_SIZE, SLOT_SIZE, function(row, data, scrollList)
		setup(row, data, scrollList)
		row.IR_sellPrice:SetHidden(true)
		row.IR_backdrop:SetEdgeColor(edgeColors[data.displayQuality]:UnpackRGBA())
	end)
end
