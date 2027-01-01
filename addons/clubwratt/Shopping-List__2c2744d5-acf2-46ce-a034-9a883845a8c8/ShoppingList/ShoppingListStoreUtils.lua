-- ShoppingListStoreUtils.lua: what an entry and a list are, as plain data with no game state.
--
-- A list is { id, name, entries = { entry, ... } }. An entry is an item or a search, in the order
-- they were put on:
--   an item   { itemLink, itemId, quality, note, maxPrice }. The item's id and its display quality
--             say which item an entry stands for: two links of the same item and quality (another
--             level, another crafter) are the same entry, which is what a shopper means; the same
--             name with another id (another furnishing called "Lantern, Brass") is not. Both are
--             numbers, so finding an entry makes no string and no table.
--   a search  { queryId, label, query }: query is a search of the trader's Browse tab in the game's
--             own form (ZO_TradingHouseSearch:CreateSearchTable, tradinghouse_shared.lua:402-408:
--             each feature's SaveToTable, so NameSearch, SearchCategory, SearchSubcategory and the
--             category's own filters by key), the form the game's Search History saves and loads.
--             It has no itemId, so no item test ever matches it.
--
-- The Short List is a list of the same shape with a role: the entries to look for first. An entry
-- on it stands for the same item or search on the player's own lists, so it holds no note and no
-- price of its own: those are read from the list that holds it (Store.Holder).
local SL = ShoppingList
local StoreUtils = {}

StoreUtils.DEFAULT_LIST_NAME = "Shopping List"
StoreUtils.SHORT_LIST_NAME = "Short List"
-- The Short List's id: lists are numbered from 1, so no list ever has it.
StoreUtils.SHORT_LIST_ID = 0

---A Short List with nothing on it.
---@return table
function StoreUtils.NewShortList()
    return { id = StoreUtils.SHORT_LIST_ID, name = StoreUtils.SHORT_LIST_NAME, entries = {} }
end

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

---Whether an entry is a search rather than an item.
---@param entry table
---@return boolean
function StoreUtils.IsQuery(entry)
    return entry.query ~= nil
end

local COPY_DEPTH = 3             -- a search table is flat in the game's own features; a nested value is copied this deep

local function Copy(value, depth)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    if depth > 0 then
        for key, inner in pairs(value) do
            out[key] = Copy(inner, depth - 1)
        end
    end
    return out
end

---A search table as the add-on keeps it: a copy, so the caller's table and the game's own stay theirs.
---@param search table
---@return table
function StoreUtils.CopySearch(search)
    return Copy(search, COPY_DEPTH)
end

local function Same(left, right, depth)
    if type(left) ~= "table" or type(right) ~= "table" then
        return left == right
    end
    if depth <= 0 then
        return false
    end
    for key, value in pairs(left) do
        if not Same(value, right[key], depth - 1) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

---Whether two search tables ask for the same search (the game's Search History compares them
---whole: AreSearchTablesEqual, tradinghousesearchhistory_manager.lua:99-102).
---@return boolean
function StoreUtils.SameSearch(left, right)
    return Same(left, right, COPY_DEPTH + 1)
end

-- The category key of the trader's whole store (tradinghousecategories_shared.lua: "AllItems").
StoreUtils.ALL_ITEMS = "AllItems"

---Whether a search narrows the store at all: it has words, or a category other than the whole
---store. A search with neither lists every listing the trader has.
---@param search table
---@return boolean
function StoreUtils.Narrows(search)
    if type(search) ~= "table" then
        return false
    end
    local words = search.NameSearch
    local category = search.SearchCategory
    return (type(words) == "string" and words ~= "") or (category ~= nil and category ~= StoreUtils.ALL_ITEMS)
end

---The entry for this search in a list, and its place.
---@param list table
---@param search table
---@return table|nil entry, integer|nil index
function StoreUtils.FindQuery(list, search)
    for index, entry in ipairs(list.entries) do
        if entry.query and StoreUtils.SameSearch(entry.query, search) then
            return entry, index
        end
    end
    return nil, nil
end

---The entry for this search id in a list, and its place.
---@param list table
---@param queryId integer
---@return table|nil entry, integer|nil index
function StoreUtils.FindQueryId(list, queryId)
    for index, entry in ipairs(list.entries) do
        if entry.query and entry.queryId == queryId then
            return entry, index
        end
    end
    return nil, nil
end

---The entry of a list that stands for the same item or the same search as an entry of another
---list, and its place. Allocates nothing: it is asked for every row drawn.
---@param list table
---@param entry table
---@return table|nil same, integer|nil index
function StoreUtils.FindSame(list, entry)
    if entry.query then
        return StoreUtils.FindQuery(list, entry.query)
    elseif entry.itemId then
        return StoreUtils.FindEntry(list, entry.itemId, entry.quality)
    end
    return nil, nil
end

---A copy of a search entry for a caller outside the add-on.
---@param entry table
---@return table { queryId, label, search }
function StoreUtils.CopyQuery(entry)
    return { queryId = entry.queryId, label = entry.label, search = StoreUtils.CopySearch(entry.query) }
end

---How many of a list's entries are items, and how many are searches.
---@param list table
---@return integer items, integer searches
function StoreUtils.Counts(list)
    local searches = 0
    for _, entry in ipairs(list.entries) do
        if entry.query then
            searches = searches + 1
        end
    end
    return #list.entries - searches, searches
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
