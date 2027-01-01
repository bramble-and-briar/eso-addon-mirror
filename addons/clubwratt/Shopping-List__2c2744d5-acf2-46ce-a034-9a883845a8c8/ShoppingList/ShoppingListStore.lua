-- ShoppingListStore.lua: the lists, saved per account and megaserver, and the public functions
-- other add-ons call to create, read, update and delete them (README.md, "API").
--
-- The saved variables hold one book of lists per megaserver (GetWorldName), since an account's
-- NA and EU characters shop at different traders:
--   savedVars.worlds[worldName] = { lists = { list, ... }, activeListId = id|nil, nextListId = n,
--                                   nextQueryId = n, shortList = list }
-- The Short List stands beside the lists, not among them: the list functions (GetLists and the
-- rest) never meet it, so no add-on written for API 2 or 3 can make it active, rename it or delete
-- it, and version 1.4.0, which reads `lists` alone, leaves it as it is.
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
local EMPTY_BOOK = { lists = {}, activeListId = nil, nextListId = 1, shortList = StoreUtils.NewShortList() }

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
        book = { lists = {}, activeListId = nil, nextListId = 1, shortList = StoreUtils.NewShortList() }
        savedVars.worlds[world] = book
    end
    return book
end

---Bring saved data of an older version to today's shape. Called once, as the add-on loads.
---@param savedVars table
function Store.Load(savedVars)
    savedVars.worlds = savedVars.worlds or {}
    for _, book in pairs(savedVars.worlds) do
        -- 1.4.0 and earlier had no Short List.
        book.shortList = book.shortList or StoreUtils.NewShortList()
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

-- ---------------------------------------------------------------- the Short List's own rules

---The Short List itself (not a copy).
---@return table list
function Store.ShortList()
    return Store.Book().shortList
end

---The entry of the player's own lists that stands for the same item or search as this one: the
---active list's where it holds one, else the first list's that does.
---@param entry table
---@return table|nil
function Store.Holder(entry)
    local active = ListFor(nil)
    local held = active and StoreUtils.FindSame(active, entry)
    if held then
        return held
    end
    for _, list in ipairs(Store.Book().lists) do
        held = StoreUtils.FindSame(list, entry)
        if held then
            return held
        end
    end
    return nil
end

---Whether an entry of any list is on the Short List too. Allocates nothing.
---@param entry table
---@return boolean
function Store.IsShort(entry)
    return StoreUtils.FindSame(Store.ShortList(), entry) ~= nil
end

---An entry just taken off a list leaves the Short List too, unless another list still holds it.
---@param entry table
---@return table|nil left the Short List's entry that went
local function LeaveShortList(entry)
    local short = Store.ShortList()
    local _, index = StoreUtils.FindSame(short, entry)
    if not index or Store.Holder(entry) then
        return nil
    end
    return table.remove(short.entries, index)
end

---Tell a change of the Short List: an item by its link, a search by its id.
---@param entry table the Short List's entry
---@param isOn boolean put on, else taken off
local function ShortChanged(entry, isOn)
    if entry.query then
        Changed(isOn and "short search added" or "short search removed", StoreUtils.SHORT_LIST_ID, entry.queryId)
    else
        Changed(isOn and "short added" or "short removed", StoreUtils.SHORT_LIST_ID, entry.itemLink)
    end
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

---Delete a list and its entries, which leave the Short List too where no other list holds them.
---When it was the active list, the first list left becomes active.
---@param listId integer
---@return boolean deleted
function SL.DeleteList(listId)
    local book = Store.Book()
    local list, index = StoreUtils.FindList(book.lists, listId)
    if not index then
        return false
    end
    table.remove(book.lists, index)
    local left = {}
    for _, entry in ipairs(list.entries) do
        left[#left + 1] = LeaveShortList(entry)
    end
    Changed("deleted", listId, nil)
    for _, entry in ipairs(left) do
        ShortChanged(entry, false)
    end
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

---Take an item off a list; it leaves the Short List too where no other list holds it.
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
    local left = LeaveShortList(entry)
    Changed("removed", list.id, entry.itemLink)
    if left then
        ShortChanged(left, false)
    end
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

---Take a search off a list; it leaves the Short List too where no other list holds the same search.
---@param searchId integer
---@param listId integer|nil nil: the active list
---@return boolean removed false when it was not on that list
function SL.RemoveSearch(searchId, listId)
    local list = ListFor(listId)
    local entry, index = nil, nil
    if list then
        entry, index = StoreUtils.FindQueryId(list, searchId)
    end
    if not index then
        return false
    end
    table.remove(list.entries, index)
    local left = LeaveShortList(entry)
    Changed("search removed", list.id, searchId)
    if left then
        ShortChanged(left, false)
    end
    return true
end

-- ---------------------------------------------------------------- public: the Short List

-- The Short List's id, as the change event names it. The list functions above know no list by it.
SL.SHORT_LIST_ID = StoreUtils.SHORT_LIST_ID

---The search entry with this id, on any list or on the Short List. Allocates nothing.
---@param searchId integer
---@return table|nil
local function SearchEntry(searchId)
    for _, list in ipairs(Store.Book().lists) do
        local entry = StoreUtils.FindQueryId(list, searchId)
        if entry then
            return entry
        end
    end
    return (StoreUtils.FindQueryId(Store.ShortList(), searchId))
end

---The Short List's items and searches in one order, as copies: an item { itemLink, note, maxPrice },
---a search { searchId, label, search }. An item's note and highest price are those of the list
---that holds it (the active list first), nil where none does.
---@return table[]
function SL.GetShortList()
    local out = {}
    for index, entry in ipairs(Store.ShortList().entries) do
        if entry.query then
            out[index] = { searchId = entry.queryId, label = entry.label, search = StoreUtils.CopySearch(entry.query) }
        else
            local held = Store.Holder(entry)
            out[index] = { itemLink = entry.itemLink, note = held and held.note, maxPrice = held and held.maxPrice }
        end
    end
    return out
end

---Put an item on the Short List. It stays on its own lists; one on no list may be put on it too.
---@param itemLink string
---@return boolean added
---@return string reason "added", "already", "not an item", "not loaded yet"
function SL.AddToShortList(itemLink)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    if not itemId then
        return false, "not an item"
    end
    if not SL.state.savedVars then
        return false, NOT_LOADED
    end
    local short = Store.ShortList()
    if StoreUtils.FindEntry(short, itemId, quality) then
        return false, "already"
    end
    local entry = { itemLink = itemLink, itemId = itemId, quality = quality }
    short.entries[#short.entries + 1] = entry
    ShortChanged(entry, true)
    return true, "added"
end

---Take an item off the Short List alone.
---@param itemLink string
---@return boolean removed false when it was not on it
function SL.RemoveFromShortList(itemLink)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    if not itemId then
        return false
    end
    local short = Store.ShortList()
    local entry, index = StoreUtils.FindEntry(short, itemId, quality)
    if not index then
        return false
    end
    table.remove(short.entries, index)
    ShortChanged(entry, false)
    return true
end

---Whether an item is on the Short List. Allocates nothing.
---@param itemLink string
---@return boolean
function SL.IsOnShortList(itemLink)
    local itemId, quality = StoreUtils.ItemOf(itemLink)
    return itemId ~= nil and StoreUtils.FindEntry(Store.ShortList(), itemId, quality) ~= nil
end

---Put a saved search on the Short List: one of a list by its id, or any search as SL.AddSearch
---takes one. It keeps the id and the label it has on a list; one on no list is given its own.
---@param search integer|table a search's id, or a search
---@param options table|nil { label = string }, for a search on no list
---@return boolean added
---@return string reason "added", "already", "no such search" (an id no list has), "not loaded yet", and SL.AddSearch's refusals
---@return integer|nil searchId
function SL.AddSearchToShortList(search, options)
    local held, query
    if type(search) == "number" then
        held = SearchEntry(search)
        if not held then
            return false, SL.state.savedVars and "no such search" or NOT_LOADED, nil
        end
        query = StoreUtils.CopySearch(held.query)
    else
        local checked, refused = Store.CheckSearch(search)
        if not checked then
            return false, refused, nil
        end
        if not SL.state.savedVars then
            return false, NOT_LOADED, nil
        end
        query, held = checked, Store.Holder({ query = checked })
    end
    local short = Store.ShortList()
    local known = StoreUtils.FindQuery(short, query)
    if known then
        return false, "already", known.queryId
    end
    local entry = { query = query }
    if held then
        entry.queryId, entry.label = held.queryId, held.label
    else
        local book = Store.Book()
        entry.queryId = book.nextQueryId or 1
        book.nextQueryId = entry.queryId + 1
        entry.label = StoreUtils.CleanNote(type(options) == "table" and options.label) or SL.DescribeSearch(query)
    end
    short.entries[#short.entries + 1] = entry
    ShortChanged(entry, true)
    return true, "added", entry.queryId
end

---The Short List's entry for the search of this id, whichever list's id it is, and its place.
local function ShortSearch(searchId)
    local entry = SearchEntry(searchId)
    if not entry then
        return nil, nil
    end
    return StoreUtils.FindQuery(Store.ShortList(), entry.query)
end

---Take a saved search off the Short List alone.
---@param searchId integer its id on the Short List, or on any list that holds the same search
---@return boolean removed false when it was not on it
function SL.RemoveSearchFromShortList(searchId)
    local entry, index = ShortSearch(searchId)
    if not index then
        return false
    end
    table.remove(Store.ShortList().entries, index)
    ShortChanged(entry, false)
    return true
end

---Whether a saved search is on the Short List. Allocates nothing.
---@param searchId integer its id on the Short List, or on any list that holds the same search
---@return boolean
function SL.IsSearchOnShortList(searchId)
    return ShortSearch(searchId) ~= nil
end

---Told by an add-on that can search the Short List by itself: the Short List's view then says so,
---naming the add-on and its setting. Kept for the UI load, so it is told at each one; a second
---announcement takes the first's place.
---@param addOnName string as the player knows it
---@param settingName string the setting's name on that add-on's settings page
---@return boolean taken false when either name is missing
function SL.AnnounceShortListSearch(addOnName, settingName)
    if type(addOnName) ~= "string" or addOnName == "" or type(settingName) ~= "string" or settingName == "" then
        return false
    end
    SL.state.shortListSearch = { addOnName = addOnName, settingName = settingName }
    return true
end

---Put an entry of any list on the Short List, or take it off, for the add-on's own rows.
---@param entry table
---@return boolean isOn whether it is on the Short List now
function Store.ToggleShort(entry)
    if Store.IsShort(entry) then
        if entry.query then
            SL.RemoveSearchFromShortList(entry.queryId)
        else
            SL.RemoveFromShortList(entry.itemLink)
        end
    elseif entry.query then
        SL.AddSearchToShortList(entry.queryId)
    else
        SL.AddToShortList(entry.itemLink)
    end
    return Store.IsShort(entry)
end

---The active list itself (not a copy), for the add-on's own trader part and screen.
---@return table|nil list
function Store.ActiveList()
    return ListFor(nil)
end

---A list itself (not a copy), for the add-on's own trader part and screen; the Short List by its id.
---@param listId integer
---@return table|nil list
function Store.List(listId)
    if listId == StoreUtils.SHORT_LIST_ID then
        return Store.ShortList()
    end
    return (StoreUtils.FindList(Store.Book().lists, listId))
end

SL.Store = Store
