AriesFurnitureCatalog = AriesFurnitureCatalog or {}
AriesFurnitureCatalog.GUI = AriesFurnitureCatalog.GUI or {}
AriesFurnitureCatalog.GUI.Tooltip = AriesFurnitureCatalog.GUI.Tooltip or {}
local MyTooltip = AriesFurnitureCatalog.GUI.Tooltip


function MyTooltip.ShowUITooltip(control, tooltiptext)
  InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 20, TOPLEFT)
  SetTooltipText(InformationTooltip, tooltiptext)
end

function MyTooltip.HideUITooltip()
  ClearTooltip(InformationTooltip)
end

function MyTooltip.GetSourceLines(itemId)
    local lines = AriesFurnitureCatalog.Data.GenItemSrcInfo(itemId, nil, false, "tooltip")
    for i, line in ipairs(lines) do
        lines[i] = zo_strformat("<<C:1>>", line)
    end
    return lines
end

function MyTooltip.UpdateTooltip(control, itemLink)
    if itemLink == nil  or itemLink == "" then
        return
    end
    local itemId = GetItemLinkItemId(itemLink)
    local tipData = MyTooltip.GetSourceLines(itemId)
    if #tipData == 0 then
        return
    end
    control:AddVerticalPadding(8)
    ZO_Tooltip_AddDivider(control)
    for _, line in ipairs(tipData) do
        control:AddLine(line)
    end
end

function MyTooltip.GetPlacedFurnitureLink( id )
	local link, collectibleLink = GetPlacedFurnitureLink(id, LINK_STYLE_BRACKETS)
	if nil == link or "" == link then
		return collectibleLink
	end
	return link
end

function MyTooltip.HookTooltips()
    local function TooltipHook(control, functionName, linkFunction)
        local original = control[functionName]
		control[functionName] = function( control, ... )
			if original then
				original( control, ... )
			end
			local link = linkFunction( ... )
			if link then
				MyTooltip.UpdateTooltip( control, link )
			end
		end
    end

    local function ItemLinkPassthrough(itemLink)
        return itemLink
    end

    EVENT_MANAGER:UnregisterForUpdate("AriesFurnitureCatalog.GUI.Tooltip.HookTooltips")
    TooltipHook(ItemTooltip, "SetBagItem", GetItemLink)
    TooltipHook(ItemTooltip, "SetTradeItem", GetTradeItemLink)
    TooltipHook(ItemTooltip, "SetBuybackItem", GetBuybackItemLink)
    TooltipHook(ItemTooltip, "SetStoreItem", GetStoreItemLink)
    TooltipHook(ItemTooltip, "SetAttachedMailItem", GetAttachedItemLink)
    TooltipHook(ItemTooltip, "SetLootItem", GetLootItemLink)
    TooltipHook(ItemTooltip, "SetTradingHouseItem", GetTradingHouseSearchResultItemLink)
    TooltipHook(ItemTooltip, "SetTradingHouseListing", GetTradingHouseListingItemLink)
    TooltipHook(ItemTooltip, "SetPlacedFurniture", function( id ) return MyTooltip.GetPlacedFurnitureLink(id) end)
    TooltipHook(ItemTooltip, "SetLink", ItemLinkPassthrough)
    TooltipHook(PopupTooltip, "SetLink", ItemLinkPassthrough)
end

function MyTooltip.Init()
    EVENT_MANAGER:RegisterForUpdate("AriesFurnitureCatalog.GUI.Tooltip.HookTooltips", 1000, MyTooltip.HookTooltips)
end
