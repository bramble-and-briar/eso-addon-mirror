local AFC = AriesFurnitureCatalog
local GUI, Data = AFC.GUI, AFC.Data
local ContextMenu = {}
GUI.ContextMenu = ContextMenu

local MENU_GROUP = GetString(SI_NAME__AFC__CONTEXT_MENU__GROUP)
local MENU_POST_NAME = GetString(SI_NAME__AFC__CONTEXT_MENU__POST_NAME)
local MENU_POST_SRC = GetString(SI_NAME__AFC__CONTEXT_MENU__POST_SRC)
local MENU_ADD_FAVORITE = GetString(SI_NAME__AFC__CONTEXT_MENU__ADD_FAVORITE)
local MENU_REMOVE_FAVORITE = GetString(SI_NAME__AFC__CONTEXT_MENU__REMOVE_FAVORITE)

local LINK_STYLE = LINK_STYLE_DEFAULT

local menuEventQueued = false

local function AddMenuEntries(itemLink)
    local furnitureId = Data.FurnitureId(itemLink)
    if furnitureId == nil then
        return
    end
    local isFavorite = Data.IsFavorite(furnitureId)
    AddCustomSubMenuItem(MENU_GROUP, {
        {
            label = MENU_POST_NAME,
            callback = function()
                GUI.Chat.PostLink(furnitureId)
            end,
        },
        {
            label = MENU_POST_SRC,
            callback = function()
                GUI.Chat.PostSource(furnitureId)
            end,
        },
        {
            label = isFavorite and MENU_REMOVE_FAVORITE or MENU_ADD_FAVORITE,
            callback = function()
                Data.ToggleFavorite(furnitureId)
                GUI.RefreshMainWindow()
            end,
        },
    })
    ShowMenu()
end

-- Right-click on a row of the addon's own furniture list
function ContextMenu.ShowMenuForLink(itemLink)
    if type(itemLink) ~= "string" or itemLink == "" then
        return
    end

    AddMenuEntries(itemLink)
end

local function QueueMenu(itemLink)
    if menuEventQueued then
        return
    end
    menuEventQueued = true
    zo_callLater(function()
        AddMenuEntries(itemLink)
        menuEventQueued = false
    end, 50)
end

-- Right-click on item links (chat links, tooltips)
function ContextMenu.OnLinkMouseUp(itemLink, mouseButton, _, _, linkType)
    if mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT then
        return
    end
    if linkType ~= ITEM_LINK_TYPE then
        return
    end
    if type(itemLink) ~= "string" or itemLink == "" then
        return
    end

    QueueMenu(itemLink)
end

-- Right-click on inventory / bank / store / guild store / trade house / craft bag slots
function ContextMenu.OnInventorySlotShowContextMenu(control)
    local slotType = ZO_InventorySlot_GetType(control)
    local itemLink = nil

    if
        slotType == SLOT_TYPE_ITEM
        or slotType == SLOT_TYPE_CRAFT_BAG_ITEM
        or slotType == SLOT_TYPE_BANK_ITEM
        or slotType == SLOT_TYPE_GUILD_BANK_ITEM
        or slotType == SLOT_TYPE_TRADING_HOUSE_POST_ITEM
    then
        local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(control)
        itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE)
    elseif slotType == SLOT_TYPE_STORE_BUY then
        itemLink = GetStoreItemLink(control.index, LINK_STYLE)
    elseif slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT then
        itemLink = GetTradingHouseSearchResultItemLink(ZO_Inventory_GetSlotIndex(control), LINK_STYLE)
    elseif slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_LISTING then
        itemLink = GetTradingHouseListingItemLink(ZO_Inventory_GetSlotIndex(control), LINK_STYLE)
    end

    if itemLink == nil or itemLink == "" then
        return
    end

    QueueMenu(itemLink)
end

function ContextMenu.Init()
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, ContextMenu.OnLinkMouseUp)
    ZO_PreHook("ZO_InventorySlot_ShowContextMenu", function(control)
        ContextMenu.OnInventorySlotShowContextMenu(control)
    end)
end
