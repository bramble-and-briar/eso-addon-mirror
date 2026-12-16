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

-- Only bind a still-present, unprotected, uncollected piece. Never report an
-- unconfirmed command as a success.
local function inCombat() return IsUnitInCombat and IsUnitInCombat("player") end
local pending={}
local function bind(bag,slot,link,automatic)
    if automatic and not (BA.savedVariables and BA.savedVariables.autoBind) then return end
    if BA.IsItemProtected(bag,slot) or GetItemLink(bag,slot,LINK_STYLE_BRACKETS)~=link then return end
    local id=GetItemLinkItemId(link)
    if not id or not IsItemLinkSetCollectionPiece(link) or IsItemSetCollectionPieceUnlocked(id) then return end
    if inCombat() then
        -- Retry only the original backpack item, not an entire bank after it closes.
        if bag==BAG_BACKPACK then pending[slot]={link=link,automatic=automatic}; return true end
        return
    end
    local ok,result
    if IsProtectedFunction and IsProtectedFunction("BindItem") and CallSecureProtected then
        ok,result=pcall(CallSecureProtected,"BindItem",bag,slot)
    else
        ok,result=pcall(BindItem,bag,slot)
    end
    if not ok or result==false then return end
    if BA.savedVariables and BA.savedVariables.printToChat then
        zo_callLater(function()
            if IsItemSetCollectionPieceUnlocked(id) then d("Item bound: "..link) end
        end,1000)
    end
    return true
end
function BA.BindAllUnknown(bag,automatic)
    if not MyUIMover.Vars or type(BindItem)~="function" or type(GetBagSize)~="function" or type(IsItemLinkSetCollectionPiece)~="function" or type(IsItemSetCollectionPieceUnlocked)~="function" then return end
    if bag==nil then bag=GetBankingBag and GetBankingBag() end
    if type(bag)~="number" or BA.disabledBags[bag] then bag=BAG_BACKPACK end
    if type(bag)~="number" then return end
    if bag==BAG_BANK and type(BAG_SUBSCRIBER_BANK)=="number" and IsESOPlusSubscriber and IsESOPlusSubscriber() then BA.BindAllUnknown(BAG_SUBSCRIBER_BANK,automatic) end
    local seen={}
    for slot=0,(tonumber(GetBagSize(bag)) or 0)-1 do
        local link=GetItemLink(bag,slot,LINK_STYLE_BRACKETS)
        if link and link~="" and IsItemLinkSetCollectionPiece(link) and not BA.IsItemProtected(bag,slot) then
            local id=GetItemLinkItemId(link)
            if id and not seen[id] and not IsItemSetCollectionPieceUnlocked(id) then
                seen[id]=bind(bag,slot,link,automatic)
            end
        end
    end
end
function BA.BindUnknown(bag,slot)
    local link=GetItemLink(bag,slot,LINK_STYLE_BRACKETS)
    if link and link~="" then bind(bag,slot,link,false) end
end
function BA.OnInventoryUpdate(_,bag,slot,isNew)
    if not (BA.savedVariables and BA.savedVariables.autoBind and bag==BAG_BACKPACK and isNew) then return end
    if BA.cumulativeBinding[bag] then return end
    BA.cumulativeBinding[bag]=true
    zo_callLater(function()
        BA.cumulativeBinding[bag]=nil
        if BA.savedVariables and BA.savedVariables.autoBind then BA.BindAllUnknown(bag,true) end
    end,2000)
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
    if EVENT_PLAYER_COMBAT_STATE then
        EVENT_MANAGER:RegisterForEvent(BA.name.."Retry",EVENT_PLAYER_COMBAT_STATE,function(_,active)
            if active then return end
            local queued=pending;pending={}
            for slot,item in pairs(queued) do bind(BAG_BACKPACK,slot,item.link,item.automatic) end
        end)
    end
	
	if type(ZO_CreateStringId)=="function" then ZO_CreateStringId("SI_BINDING_NAME_JHUI_BINDALL", "Bind all not collected items") end
	if SLASH_COMMANDS then SLASH_COMMANDS["/bindall"] = function() BA.BindAllUnknown() end end
	
	if not EVENT_INVENTORY_SINGLE_SLOT_UPDATE then return end
	EVENT_MANAGER:RegisterForEvent(BA.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, BA.OnInventoryUpdate)
	if REGISTER_FILTER_IS_NEW_ITEM then EVENT_MANAGER:AddFilterForEvent(BA.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_IS_NEW_ITEM, true) end
	if REGISTER_FILTER_BAG_ID and BAG_BACKPACK then EVENT_MANAGER:AddFilterForEvent(BA.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK) end
end

MyUIMover.Register(BA.Initialize)