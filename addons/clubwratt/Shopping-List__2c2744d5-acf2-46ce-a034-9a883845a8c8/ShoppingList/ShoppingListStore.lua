-- ShoppingListStore.lua: the lists, saved per account and megaserver, and the public functions
-- other add-ons call to create, read, update and delete them (README.md, "API").
--
-- The saved variables hold one book of lists per megaserver (GetWorldName), since an account's
-- NA and EU characters shop at different traders:
--   savedVars.worlds[worldName] = { lists = { list, ... }, activeListId = id|nil, nextListId = n }
-- Every change is told once through the change event, SL.EVENT_CHANGED (change, listId, itemLink);
-- a search's change names the search's id in itemLink's place ("search added", "search removed").
-- A list's entries are items and searches in one order (ShoppingListStoreUtils.lua); the API's
-- item functions (GetEntries and the rest) see the items only, so an add-on written for API 2 never
-- meets a search, and the search functions (AddSearch and the rest) see the searches.
local SL = ShoppingList
local StoreUtils = SL.StoreUtils
local Store = {}

local NOT_LOADED = "not loaded yet"

-- Until the saved variables have loaded (this add-on's EVENT_ADD_ON_LOADED) a read sees this empty
-- book, and a change that would write is refused: nothing is taken that could not be kept.
local EMPTY_BOOK = { lists = {}, activeListId = nil, nextListId = 1 }

---The lists of the current megaserver.
---@return table book
function Store.Book()
    local savedVars = SL.state.savedVars
    if not savedVars then
        return EMPTY_BOOK
    end
    local world = GetWorldName() or ""
    local book = savedVars.worlds[world]
    if not book then
        book = { lists = {}, activeListId = nil, nextListId = 1 }
        savedVars.worlds[world] = book
    end
    return book
end

---Bring saved data of an older version to today's shape. Called once, as the add-on loads.
---@param savedVars table
function Store.Load(savedVars)
    savedVars.worlds = savedVars.worlds or {}
    for _, book in pairs(savedVars.worlds) do
        for _, list in ipairs(book.lists or {}) do
            for _, entry in ipairs(list.entries or {}) do
                StoreUtils.Upgrade(entry)
            end
        end
    end
end

---The list a caller means: the one named, else the active one.
---@param listId integer|nil
---@return table|nil list
local function ListFor(listId)
    local book = Store.Book()
    return (StoreUtils.FindList(book.lists, listId or book.activeListId))
end

local function Changed(change, listId, itemLink)
    SL.Fire(SL.EVENT_CHANGED, change, listId, itemLink)
end

-- ---------------------------------------------------------------- public: lists

---Every list, in order, as copies: { id, name, count, isActive }.
---@return table[]
function SL.GetLists()
    local book = Store.Book()
    local out = {}
    for _, list in ipairs(book.lists) do
        local items, searches = StoreUtils.Counts(list)
        out[#out + 1] = { id = list.id, name = list.name, count = items, searchCount = searches, isActive = list.id == book.activeListId }
    end
    return out
end

---The active list's id, or nil when there are no lists.
---@return integer|nil
function SL.GetActiveListId()
    return Store.Book().activeListId
end

---Make a list the active one.
---@param listId integer
---@return boolean ok false when there is no such list
function SL.SetActiveList(listId)
    local book = Store.Book()
    if not StoreUtils.FindList(book.lists, listId) then
        return false
    end
    if book.activeListId ~= listId then
        book.activeListId = listId
        Changed("active", listId, nil)
    end
    return true
end

---Make a new, empty list. The first list made becomes the active one.
---@param name string|nil the list's name; "List N" when nil or empty
---@return integer|nil listId nil before the saved data has loaded
---@return string|nil reason "not loaded yet"
function SL.CreateList(name)
    if not SL.state.savedVars then
        return nil, NOT_LOADED
    end
    local book = Store.Book()
    local listId = book.nextListId or (#book.lists + 1)
    book.nextListId = listId + 1
    if type(name) ~= "string" or name == "" then
        name = SL.Fmt("List %d", listId)
    end
    book.lists[#book.lists + 1] = { id = listId, name = name, entries = {} }
    Changed("created", listId, nil)
    if not book.activeListId then
        SL.SetActiveList(listId)
    end
    return listId
end

---Give a list another name.
---@param listId integer
---@param name string not empty
---@return boolean renamed false when there is no such list or the name is empty
function SL.RenameList(listId, name)
    local list = StoreUtils.FindList(Store.Book().lists, listId)
    if not list or type(name) ~= "string" or name == "" then
        return false
    end
    if list.name ~= name then
        list.name = name
        Changed("renamed", listId, nil)
    end
    return true
end

---Delete a list and its entries. When it was the active list, the first list left becomes active.
---@param listId integer
---@return boolean deleted
function SL.DeleteList(listId)
    local book = Store.Book()
    local _, index = StoreUtils.FindList(book.lists, listId)
    if not index then
        return false
    end
    table.remove(book.lists, index)
    Changed("deleted", listId, nil)
    if book.activeListId == listId then
        book.activeListId = nil
        if book.lists[1] then
            SL.SetActiveList(book.lists[1].id)
        else
            Changed("active", nil, nil)
        end
    end
    return true
end

-- ---------------------------------------------------------------- public: entries

---A list's items, in order, as copies: { itemLink, note, maxPrice }. Its searches are left out
---(SL.GetSearches).
---@param listId integer|nil nil: the active list
---@return table[] entries empty when there is no such list
function SL.GetEntries(listId)
    local list = ListFor(listId)
    local out = {}
    if list then
        for _, entry in ipairs(list.entries) do
            if not entry.query then
                out[#out + 1] = StoreUtils.CopyEntry(entry)
            end
        end
    end
    return out
end

---Put an item on a list.
---@param itemLink string
---@param listId integer|nil nil: the active list; with no list at all, one named "Shopping List" is made
---@param options table|nil { note = string, maxPrice = gold for one }
---@return boolean added
---@return string reason "added", "already" (on that list, left as it was), "not an item", "no such list", "not loaded yet"
function SL.AddItem(itemLink, listId, options)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    if not itemId then
        return false, "not an item"
    end
    if not SL.state.savedVars then
        return false, NOT_LOADED
    end
    if not listId and not Store.Book().activeListId then
        SL.CreateList(StoreUtils.DEFAULT_LIST_NAME)
    end
    local list = ListFor(listId)
    if not list then
        return false, "no such list"
    end
    if StoreUtils.FindEntry(list, itemId, quality) then
        return false, "already"
    end
    options = type(options) == "table" and options or {}
    list.entries[#list.entries + 1] = {
        itemLink = itemLink,
        itemId = itemId,
        quality = quality,
        note = StoreUtils.CleanNote(options.note),
        maxPrice = StoreUtils.CleanPrice(options.maxPrice),
    }
    Changed("added", list.id, itemLink)
    return true, "added"
end

---Change an entry's note or highest price. A field left out of details is left as it was; a field
---set to false is cleared.
---@param itemLink string
---@param listId integer|nil nil: the active list
---@param details table { note = string|false, maxPrice = integer|false }
---@return boolean updated false when the item is not on that list
function SL.SetEntryDetails(itemLink, listId, details)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    local list = itemId and ListFor(listId)
    local entry = list and StoreUtils.FindEntry(list, itemId, quality)
    if not entry or type(details) ~= "table" then
        return false
    end
    if details.note ~= nil then
        entry.note = StoreUtils.CleanNote(details.note)
    end
    if details.maxPrice ~= nil then
        entry.maxPrice = StoreUtils.CleanPrice(details.maxPrice)
    end
    Changed("updated", list.id, entry.itemLink)
    return true
end

---Take an item off a list.
---@param itemLink string
---@param listId integer|nil nil: the active list
---@return boolean removed false when it was not on that list
function SL.RemoveItem(itemLink, listId)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    local list = itemId and ListFor(listId)
    local entry, index = nil, nil
    if list then
        entry, index = StoreUtils.FindEntry(list, itemId, quality)
    end
    if not index then
        return false
    end
    table.remove(list.entries, index)
    Changed("removed", list.id, entry.itemLink)
    return true
end

---Whether an item is on a list. Allocates nothing: another add-on may ask it for every row it draws.
---@param itemLink string
---@param listId integer|nil nil: the active list
---@return boolean onList
function SL.IsOnList(itemLink, listId)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    local list = itemId and ListFor(listId)
    return list ~= nil and StoreUtils.FindEntry(list, itemId, quality) ~= nil
end

-- ---------------------------------------------------------------- public: searches

---The game's description of a trader category, by its key (ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS,
---made at UI load whether a trader is open or not); nil where the game has no such key.
local function CategoryParams(key)
    local map = rawget(_G, "ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS")
    return type(map) == "table" and key ~= nil and map[key] or nil
end

---A search as a list keeps it: a copy, checked against the game's categories as the game's Search
---History checks its own (IsSearchTableValid, tradinghousesearchhistory_manager.lua:88-97), with the
---category's first subcategory filled in where a search made by hand names none (the game's
---Browse tab opens a category on its first, gamepad/tradinghousecategories_gamepad.lua:97).
---@param search any
---@return table|nil search, string|nil reason "not a search", "whole store", "unknown category", "unknown subcategory"
function Store.CheckSearch(search)
    if type(search) ~= "table" then
        return nil, "not a search"
    end
    local copy = StoreUtils.CopySearch(search)
    if not StoreUtils.Narrows(copy) then
        return nil, "whole store"
    end
    local key = copy.SearchCategory
    if key ~= nil and rawget(_G, "ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS") then
        local params = CategoryParams(key)
        if not params then
            return nil, "unknown category"
        end
        if copy.SearchSubcategory == nil then
            copy.SearchSubcategory = params:GetSubcategoryKey(1)
        elseif not params:GetSubcategoryIndexForKey(copy.SearchSubcategory) then
            return nil, "unknown subcategory"
        end
    end
    return copy, nil
end

---A category's words for the player, as the game's short description gives them
---(GetCategoryDescriptionFromTable, tradinghousecategories_shared.lua:77-99): its name, and its
---subcategory's where that is not the first ("all") one.
local function CategoryWords(search)
    local params = CategoryParams(search.SearchCategory)
    if not params then
        return tostring(search.SearchCategory)
    end
    local ok, text = pcall(function()
        local parts = { params:GetFormattedName() }
        local index = params:GetSubcategoryIndexForKey(search.SearchSubcategory)
        if index and index ~= 1 then
            parts[#parts + 1] = params:GetSubcategoryName(index)
        end
        return table.concat(parts, ", ")
    end)
    return ok and text or tostring(search.SearchCategory)
end

---The words a search is shown by: the game's own short description at an open trader (its words
---and category, as Search History shows them), else its words and its category's name, read from
---the game's categories, which need no trader.
---@param search table
---@return string
function SL.DescribeSearch(search)
    local tradingSearch = rawget(_G, "TRADING_HOUSE_SEARCH")
    if tradingSearch and tradingSearch.features and tradingSearch.features.nameSearchFeature
        and tradingSearch.features.searchCategoryFeature then
        local ok, text = pcall(tradingSearch.GenerateSearchTableShortDescription, tradingSearch, search)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    local parts = {}
    if type(search.NameSearch) == "string" and search.NameSearch ~= "" then
        parts[#parts + 1] = search.NameSearch
    end
    if search.SearchCategory and search.SearchCategory ~= StoreUtils.ALL_ITEMS then
        parts[#parts + 1] = CategoryWords(search)
    end
    return #parts > 0 and table.concat(parts, ", ") or "search"
end

---A list's searches, in order, as copies: { searchId, label, search }.
---@param listId integer|nil nil: the active list
---@return table[] empty when there is no such list
function SL.GetSearches(listId)
    local list = ListFor(listId)
    local out = {}
    if list then
        for _, entry in ipairs(list.entries) do
            if entry.query then
                local copy = StoreUtils.CopyQuery(entry)
                out[#out + 1] = { searchId = copy.queryId, label = copy.label, search = copy.search }
            end
        end
    end
    return out
end

---Put a search on a list: a search of the trader's Browse tab in the game's own form
---(TRADING_HOUSE_SEARCH:CreateSearchTable(), or an entry's searchTable of the game's Search
---History), or one an add-on makes in that form ({ NameSearch = "akaviri", SearchCategory = key,
---SearchSubcategory = key }, the keys of ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS).
---@param search table
---@param listId integer|nil nil: the active list; with no list at all, one named "Shopping List" is made
---@param options table|nil { label = string }: the words it is shown by (else SL.DescribeSearch)
---@return boolean added
---@return string reason "added", "already", "not a search", "whole store" (no words and no category), "unknown category", "unknown subcategory", "no such list", "not loaded yet"
---@return integer|nil searchId
function SL.AddSearch(search, listId, options)
    local checked, refused = Store.CheckSearch(search)
    if not checked then
        return false, refused, nil
    end
    search = checked
    if not SL.state.savedVars then
        return false, NOT_LOADED, nil
    end
    if not listId and not Store.Book().activeListId then
        SL.CreateList(StoreUtils.DEFAULT_LIST_NAME)
    end
    local list = ListFor(listId)
    if not list then
        return false, "no such list", nil
    end
    local known = StoreUtils.FindQuery(list, search)
    if known then
        return false, "already", known.queryId
    end
    options = type(options) == "table" and options or {}
    local book = Store.Book()
    local searchId = book.nextQueryId or 1
    book.nextQueryId = searchId + 1
    local label = StoreUtils.CleanNote(options.label) or SL.DescribeSearch(search)
    list.entries[#list.entries + 1] = { queryId = searchId, label = label, query = search }
    Changed("search added", list.id, searchId)
    return true, "added", searchId
end

---The id of a search on a list, where that list holds the same search.
---@param search table
---@param listId integer|nil nil: the active list
---@return integer|nil searchId
function SL.FindSearch(search, listId)
    search = Store.CheckSearch(search)
    local list = search and ListFor(listId)
    local entry = list and StoreUtils.FindQuery(list, search)
    return entry and entry.queryId or nil
end

---Take a search off a list.
---@param searchId integer
---@param listId integer|nil nil: the active list
---@return boolean removed false when it was not on that list
function SL.RemoveSearch(searchId, listId)
    local list = ListFor(listId)
    local _, index = nil, nil
    if list then
        _, index = StoreUtils.FindQueryId(list, searchId)
    end
    if not index then
        return false
    end
    table.remove(list.entries, index)
    Changed("search removed", list.id, searchId)
    return true
end

---The active list itself (not a copy), for the add-on's own trader part and screen.
---@return table|nil list
function Store.ActiveList()
    return ListFor(nil)
end

---A list itself (not a copy), for the add-on's own trader part and screen.
---@param listId integer
---@return table|nil list
function Store.List(listId)
    return (StoreUtils.FindList(Store.Book().lists, listId))
end

SL.Store = Store
