-- BindAll 1.5 by ownedbynico; adapted from the supplied MyUI console version.
JHUI_BindAll = JHUI_BindAll or {}
local BA = JHUI_BindAll
BA.name = "JHUI_BindAll"
BA.version = "1.5"

BA.cumulativeBinding = {}

-- Some inventory bag constants are absent on the console UI build.
-- Never use a nil global as a table key during addon loading.
BA.disabledBags = {}
for _, bagName in ipairs({ "BAG_GUILDBANK", "BAG_BUYBACK", "BAG_DELETE" }) do
    local bagId = _G[bagName]
    if type(bagId) == "number" then
        BA.disabledBags[bagId] = true
    end
end

function BA.BindAllUnknown(bag)
    if not MyUIMover.Vars or type(BindItem)~="function" or type(GetBagSize)~="function" or type(IsItemLinkSetCollectionPiece)~="function" or type(IsItemSetCollectionPieceUnlocked)~="function" then return end
	
	if bag == nil then
        bag = type(GetBankingBag) == "function" and GetBankingBag() or nil
    end
    if type(bag) ~= "number" then bag = BAG_BACKPACK end
    if type(bag) ~= "number" then return end
	
	-- filter bags
	if BA.disabledBags[bag] ~= nil then bag = BAG_BACKPACK end
	
	-- also iterate the eso plus bank
	if bag == BAG_BANK and type(BAG_SUBSCRIBER_BANK)=="number" and type(IsESOPlusSubscriber)=="function" and IsESOPlusSubscriber() == true then BA.BindAllUnknown(BAG_SUBSCRIBER_BANK) end
	
	local items = {}
	
	-- scan bag
	for slot = 0, (tonumber(GetBagSize(bag)) or 0) - 1 do
		local itemLink = GetItemLink(bag, slot, LINK_STYLE_BRACKETS)
		if IsItemLinkSetCollectionPiece(itemLink) == true and IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(itemLink)) == false then
			local itemName = GetItemLinkItemId(itemLink)
			if itemName~=nil and items[itemName] == nil then
				items[itemName] = {}
				items[itemName].link = itemLink
				items[itemName].slot = slot
			end
		end
	end
	
	-- bind items
	for item, info in pairs(items) do
		if BA.IsItemProtected(bag, info.slot) == false and GetItemLink(bag, info.slot, LINK_STYLE_BRACKETS)==info.link and not IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(info.link)) then
			BindItem(bag, info.slot)
			if BA.savedVariables and BA.savedVariables.printToChat == true then
				d("Item bound: " .. info.link)
			end
		end
	end
end

function BA.BindUnknown(bag, slot)
    if not MyUIMover.Vars or type(BindItem)~="function" then return end
	if BA.IsItemProtected(bag, slot) == false then
		local itemLink = GetItemLink(bag, slot, LINK_STYLE_BRACKETS)
		if IsItemLinkSetCollectionPiece(itemLink) == true and IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(itemLink)) == false then
			BindItem(bag, slot)
			if BA.savedVariables and BA.savedVariables.printToChat == true then
				d("Item bound: " .. itemLink)
			end
		end
	end
end

function BA.OnInventoryUpdate(_, bag, slot, isNew, _, updateReason, _)
	if BA.savedVariables and BA.savedVariables.autoBind == true then
        if type(bag) ~= "number" or bag~=BAG_BACKPACK or not isNew then return end
        if BA.cumulativeBinding[bag] ~= true then
			BA.cumulativeBinding[bag] = true
			zo_callLater(function()
				BA.cumulativeBinding[bag] = nil
				BA.BindAllUnknown(bag)
			end, 2000)
		end
	end
end

function BA.IsItemProtected(bagId, slotIndex)
	if type(IsItemPlayerLocked)=="function" and IsItemPlayerLocked(bagId,slotIndex) then return true end
	if FCOIS and FCOIS.addonVars and type(FCOIS.IsMarked)=="function" then
		if FCOIS.addonVars.gPlayerActivated then
			local marked = FCOIS.IsMarked(bagId, slotIndex, -1, nil)
			return marked
		end
	end
	return false
end

function BA.Initialize()
	
	BA.initMenu()
	
	if type(ZO_CreateStringId)=="function" then ZO_CreateStringId("SI_BINDING_NAME_JHUI_BINDALL", "Bind all not collected items") end
	if SLASH_COMMANDS then SLASH_COMMANDS["/bindall"] = function() BA.BindAllUnknown() end end
	
	if not EVENT_INVENTORY_SINGLE_SLOT_UPDATE then return end
	EVENT_MANAGER:RegisterForEvent(BA.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, BA.OnInventoryUpdate)
	if REGISTER_FILTER_IS_NEW_ITEM then EVENT_MANAGER:AddFilterForEvent(BA.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_IS_NEW_ITEM, true) end
	if REGISTER_FILTER_BAG_ID and BAG_BACKPACK then EVENT_MANAGER:AddFilterForEvent(BA.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK) end
end

MyUIMover.Register(BA.Initialize)