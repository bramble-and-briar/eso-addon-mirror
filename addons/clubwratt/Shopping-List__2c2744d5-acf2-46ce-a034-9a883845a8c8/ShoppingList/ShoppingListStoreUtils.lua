-- ShoppingListStoreUtils.lua: what an entry and a list are, as plain data with no game state.
--
-- A list is { id, name, entries = { entry, ... } }; an entry is { itemLink, itemId, quality, note,
-- maxPrice }. The item's id and its display quality say which item an entry stands for: two links
-- of the same item and quality (another level, another crafter) are the same entry, which is what
-- a shopper means; the same name with another id (another furnishing called "Lantern, Brass") is
-- not. Both are numbers, so finding an entry makes no string and no table.
local SL = ShoppingList
local StoreUtils = {}

StoreUtils.DEFAULT_LIST_NAME = "Shopping List"

---Which item a link stands for, as two numbers; nil when the text is not an item link.
---Allocates nothing: the pattern test returns positions only.
---@param itemLink string
---@return integer|nil itemId
---@return integer|nil quality the item's display quality
function StoreUtils.ItemOf(itemLink)
    if type(itemLink) ~= "string" or not itemLink:find("^|H%d:item:%d+") then
        return nil, nil
    end
    local itemId = GetItemLinkItemId(itemLink)
    if not itemId or itemId == 0 then
        return nil, nil
    end
    return itemId, GetItemLinkDisplayQuality(itemLink) or 0
end

---The list with this id among the lists, and its place.
---@param lists table[]
---@param listId integer
---@return table|nil list, integer|nil index
function StoreUtils.FindList(lists, listId)
    for index, list in ipairs(lists) do
        if list.id == listId then
            return list, index
        end
    end
    return nil, nil
end

---The entry for this item in a list, and its place.
---@param list table
---@param itemId integer
---@param quality integer
---@return table|nil entry, integer|nil index
function StoreUtils.FindEntry(list, itemId, quality)
    for index, entry in ipairs(list.entries) do
        if entry.itemId == itemId and entry.quality == quality then
            return entry, index
        end
    end
    return nil, nil
end

---Whether a link is an entry's item.
---@param entry table
---@param itemLink string
---@return boolean
function StoreUtils.Matches(entry, itemLink)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    return itemId ~= nil and entry.itemId == itemId and entry.quality == quality
end

---An entry saved by version 0.1.0 named its item by a text key "<item id>:<quality>": read once
---into the two numbers, and the key let go.
---@param entry table
function StoreUtils.Upgrade(entry)
    if entry.key and not entry.itemId then
        local itemId, quality = tostring(entry.key):match("^(%d+):(%d+)$")
        entry.itemId, entry.quality = tonumber(itemId), tonumber(quality)
    end
    entry.key = nil
end

---A copy of an entry for a caller outside the add-on: a caller who changes it changes nothing saved.
---@param entry table
---@return table
function StoreUtils.CopyEntry(entry)
    return { itemLink = entry.itemLink, note = entry.note, maxPrice = entry.maxPrice }
end

---A highest price as the add-on keeps it: a whole number of gold above zero, else none.
---@param value any
---@return integer|nil
function StoreUtils.CleanPrice(value)
    local price = tonumber(value)
    if not price or price <= 0 then
        return nil
    end
    return math.floor(price + 0.5)
end

---A note as the add-on keeps it: text of up to 200 characters, else none.
---@param value any
---@return string|nil
function StoreUtils.CleanNote(value)
    if type(value) ~= "string" or value == "" then
        return nil
    end
    return value:sub(1, 200)
end

SL.StoreUtils = StoreUtils
