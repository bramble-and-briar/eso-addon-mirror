-- ShoppingListStore.lua: the lists, saved per account and megaserver, and the public functions
-- other add-ons call to read and change them (documented in README.md, "API").
--
-- The saved variables hold one book of lists per megaserver (GetWorldName), since an account's
-- NA and EU characters shop at different traders:
--   savedVars.worlds[worldName] = { lists = { list, ... }, activeListId = id|nil, nextListId = n }
local SL = ShoppingList
local StoreUtils = SL.StoreUtils
local Store = {}

-- Until the saved variables have loaded (EVENT_ADD_ON_LOADED), a book in memory stands in, so an
-- add-on that calls the API before then gets no error. What it changes there is not kept: once the
-- saved variables load, they are the book. Call the API from EVENT_ADD_ON_LOADED of this add-on or later.
local fallbackBook = { lists = {}, activeListId = nil, nextListId = 1 }

---The lists of the current megaserver.
---@return table book
function Store.Book()
    local savedVars = SL.state.savedVars
    if not savedVars then
        return fallbackBook
    end
    savedVars.worlds = savedVars.worlds or {}
    local world = GetWorldName() or ""
    local book = savedVars.worlds[world]
    if not book then
        book = { lists = {}, activeListId = nil, nextListId = 1 }
        savedVars.worlds[world] = book
    end
    return book
end

---The list a caller means: the one named, else the active one.
---@param listId integer|nil
---@return table|nil list
local function ListFor(listId)
    local book = Store.Book()
    return (StoreUtils.FindList(book.lists, listId or book.activeListId))
end

-- ---------------------------------------------------------------- public: lists

---Every list, in order, as copies: { id, name, count, isActive }.
---@return table[]
function SL.GetLists()
    local book = Store.Book()
    local out = {}
    for _, list in ipairs(book.lists) do
        out[#out + 1] = { id = list.id, name = list.name, count = #list.entries, isActive = list.id == book.activeListId }
    end
    return out
end

---The active list's id, or nil when there are no lists.
---@return integer|nil
function SL.GetActiveListId()
    return Store.Book().activeListId
end

---Make a list the active one (the one Search List searches and adds go to).
---@param listId integer
---@return boolean changed false when there is no such list
function SL.SetActiveList(listId)
    local book = Store.Book()
    if not StoreUtils.FindList(book.lists, listId) then
        return false
    end
    if book.activeListId ~= listId then
        book.activeListId = listId
        SL.Fire(SL.EVENT_ACTIVE_LIST_CHANGED, listId)
    end
    return true
end

---Make a new, empty list. The first list made becomes the active one.
---@param name string|nil the list's name; "List N" when nil or empty
---@return integer listId
function SL.CreateList(name)
    local book = Store.Book()
    local listId = book.nextListId or (#book.lists + 1)
    book.nextListId = listId + 1
    if type(name) ~= "string" or name == "" then
        name = SL.Fmt("List %d", listId)
    end
    table.insert(book.lists, { id = listId, name = name, entries = {} })
    SL.Fire(SL.EVENT_LIST_CHANGED, listId, "created", nil)
    if not book.activeListId then
        SL.SetActiveList(listId)
    end
    return listId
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
    SL.Fire(SL.EVENT_LIST_CHANGED, listId, "deleted", nil)
    if book.activeListId == listId then
        book.activeListId = nil
        if book.lists[1] then
            SL.SetActiveList(book.lists[1].id)
        else
            SL.Fire(SL.EVENT_ACTIVE_LIST_CHANGED, nil)
        end
    end
    return true
end

---A list's entries, in order, as copies: { itemLink, note, maxPrice }.
---@param listId integer|nil nil: the active list
---@return table[] entries empty when there is no such list
function SL.GetEntries(listId)
    local list = ListFor(listId)
    local out = {}
    if list then
        for _, entry in ipairs(list.entries) do
            out[#out + 1] = StoreUtils.CopyEntry(entry)
        end
    end
    return out
end

-- ---------------------------------------------------------------- public: entries

---Put an item on a list.
---@param itemLink string
---@param listId integer|nil nil: the active list; with no list at all, one named "Shopping List" is made
---@param options table|nil { note = string, maxPrice = gold for one }
---@return boolean added
---@return string reason "added", "already" (on that list, left as it was), "not an item", "no such list"
function SL.AddItem(itemLink, listId, options)
    local key = StoreUtils.KeyOf(itemLink)
    if not key then
        return false, "not an item"
    end
    local book = Store.Book()
    if not listId and not book.activeListId then
        SL.CreateList(StoreUtils.DEFAULT_LIST_NAME)
    end
    local list = ListFor(listId)
    if not list then
        return false, "no such list"
    end
    if StoreUtils.FindEntry(list, key) then
        return false, "already"
    end
    options = type(options) == "table" and options or {}
    table.insert(list.entries, {
        itemLink = itemLink,
        key = key,
        note = StoreUtils.CleanNote(options.note),
        maxPrice = StoreUtils.CleanPrice(options.maxPrice),
    })
    SL.Log("list %d: added %s", list.id, itemLink)
    SL.Fire(SL.EVENT_LIST_CHANGED, list.id, "added", itemLink)
    return true, "added"
end

---Take an item off a list.
---@param itemLink string
---@param listId integer|nil nil: the active list
---@return boolean removed false when it was not on that list
function SL.RemoveItem(itemLink, listId)
    local key = StoreUtils.KeyOf(itemLink)
    local list = ListFor(listId)
    if not (key and list) then
        return false
    end
    local entry, index = StoreUtils.FindEntry(list, key)
    if not index then
        return false
    end
    table.remove(list.entries, index)
    SL.Log("list %d: removed %s", list.id, entry.itemLink)
    SL.Fire(SL.EVENT_LIST_CHANGED, list.id, "removed", entry.itemLink)
    return true
end

---Change an entry's note or highest price. A field left out of details is left as it was; a field
---set to false is cleared.
---@param itemLink string
---@param listId integer|nil nil: the active list
---@param details table { note = string|false, maxPrice = integer|false }
---@return boolean updated false when the item is not on that list
function SL.SetEntryDetails(itemLink, listId, details)
    local key = StoreUtils.KeyOf(itemLink)
    local list = ListFor(listId)
    local entry = key and list and StoreUtils.FindEntry(list, key)
    if not entry or type(details) ~= "table" then
        return false
    end
    if details.note ~= nil then
        entry.note = StoreUtils.CleanNote(details.note)
    end
    if details.maxPrice ~= nil then
        entry.maxPrice = StoreUtils.CleanPrice(details.maxPrice)
    end
    SL.Fire(SL.EVENT_LIST_CHANGED, list.id, "updated", entry.itemLink)
    return true
end

---Whether an item is on a list.
---@param itemLink string
---@param listId integer|nil nil: on any list
---@return boolean onList
---@return integer[] listIds the lists that hold it (every list when listId is nil)
function SL.IsOnList(itemLink, listId)
    local key = StoreUtils.KeyOf(itemLink)
    local found = {}
    if not key then
        return false, found
    end
    for _, list in ipairs(Store.Book().lists) do
        if (listId == nil or list.id == listId) and StoreUtils.FindEntry(list, key) then
            found[#found + 1] = list.id
        end
    end
    return #found > 0, found
end

---The active list itself (not a copy), for the add-on's own search and screen.
---@return table|nil list
function Store.ActiveList()
    return ListFor(nil)
end

---A list itself (not a copy), for the add-on's own screen.
---@param listId integer
---@return table|nil list
function Store.List(listId)
    return (StoreUtils.FindList(Store.Book().lists, listId))
end

SL.Store = Store
