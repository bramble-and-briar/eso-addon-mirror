-- ShoppingListStoreUtils.lua: what an entry and a list are, as plain data with no game state.
--
-- A list is { id, name, entries = { entry, ... } }; an entry is { itemLink, key, note, maxPrice }.
-- The key says which item an entry stands for: the item's id and its quality. Two links of the
-- same item and quality (another level, another crafter) are the same entry, which is what a
-- shopper means; the same name with another id (another furnishing called "Lantern, Brass") is not.
local SL = ShoppingList
local StoreUtils = {}

StoreUtils.DEFAULT_LIST_NAME = "Shopping List"

---The entry key of an item link, or nil when the text is not an item link.
---@param itemLink string
---@return string|nil key "<item id>:<display quality>"
function StoreUtils.KeyOf(itemLink)
    if type(itemLink) ~= "string" or not itemLink:find("^|H%d:item:%d+") then
        return nil
    end
    local itemId = GetItemLinkItemId(itemLink)
    if not itemId or itemId == 0 then
        return nil
    end
    return SL.Fmt("%d:%d", itemId, GetItemLinkDisplayQuality(itemLink) or 0)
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

---The entry with this key in a list, and its place.
---@param list table
---@param key string
---@return table|nil entry, integer|nil index
function StoreUtils.FindEntry(list, key)
    for index, entry in ipairs(list.entries) do
        if entry.key == key then
            return entry, index
        end
    end
    return nil, nil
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
