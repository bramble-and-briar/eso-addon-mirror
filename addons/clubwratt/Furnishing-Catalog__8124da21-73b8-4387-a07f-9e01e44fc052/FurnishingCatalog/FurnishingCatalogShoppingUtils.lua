-- FurnishingCatalogShoppingUtils.lua: pure helpers for the shopping lists (no game calls but
-- zo_strlower, the game's lower case).
--
-- The lists live in the Shopping List add-on (ShoppingActions is the one adapter to it). The
-- catalog sees each list as a plain table derived from the add-on's own:
--   { id = <the add-on's list id>, name = "Bedroom", isActive = true|nil, items = { itemId, ... } }
-- A furnishing is named by its item id: one id is one furnishing, whatever link it was added by.
--
-- Up to 1.8.1 the catalog kept its own lists in its saved variables (savedVars.shopping):
--   { nextId = 2, lastUsedId = 1, lists = { { id = 1, name = "Default", items = { itemId, ... } }, ... } }
-- Nothing writes that store any more; it is read at each load, to move into the Shopping List
-- add-on what of it has not moved yet (MovePlan, MoveLeft).
local FC = FurnishingCatalog

local ShoppingUtils = {}

-- The old store's list 1, which it made by itself as "Default" and never let go.
ShoppingUtils.OLD_DEFAULT_ID = 1
ShoppingUtils.OLD_DEFAULT_NAME = "Default"
ShoppingUtils.MAX_NAME_LENGTH = 30
ShoppingUtils.MAX_LISTS = 25

---A list among the lists, by id.
---@param lists FurnishingCatalogShoppingList[]
---@param listId integer|nil
---@return FurnishingCatalogShoppingList|nil
function ShoppingUtils.Find(lists, listId)
    for _, list in ipairs(lists) do
        if list.id == listId then
            return list
        end
    end
    return nil
end

---A list name as names are compared: without spaces at either end and without case. The game's
---zo_strlower knows letters beyond A-Z (string.lower does not), so "KÜCHE" is "küche".
---@param name any
---@return string
function ShoppingUtils.NameKey(name)
    local trimmed = string.gsub(string.gsub(tostring(name or ""), "^%s+", ""), "%s+$", "")
    local lower = rawget(_G, "zo_strlower") or string.lower
    return lower(trimmed)
end

---A list among the lists, by name, compared as NameKey compares.
---@param lists FurnishingCatalogShoppingList[]
---@param name string
---@return FurnishingCatalogShoppingList|nil
function ShoppingUtils.FindByName(lists, name)
    local key = ShoppingUtils.NameKey(name)
    for _, list in ipairs(lists) do
        if ShoppingUtils.NameKey(list.name) == key then
            return list
        end
    end
    return nil
end

---One list as the catalog sees it, from the Shopping List add-on's list and entries: the item
---ids in the entries' order, each once.
---@param info { id: integer, name: string, isActive: boolean|nil }
---@param entries { itemLink: string }[]
---@param itemIdOf fun(itemLink: string): integer|nil
---@return FurnishingCatalogShoppingList
function ShoppingUtils.ListView(info, entries, itemIdOf)
    local items, seen = {}, {}
    for _, entry in ipairs(entries) do
        local itemId = itemIdOf(entry.itemLink)
        if itemId and itemId ~= 0 and not seen[itemId] then
            seen[itemId] = true
            items[#items + 1] = itemId
        end
    end
    return { id = info.id, name = info.name, isActive = info.isActive or nil, items = items }
end

---Check a list name: trimmed, 1 to MAX_NAME_LENGTH characters, not the name of another list
---(compared without case).
---@param lists FurnishingCatalogShoppingList[]
---@param name any
---@param exceptId integer|nil the list being renamed, which may keep its own name
---@return string|nil cleanName
---@return string|nil reason "empty", "long" or "taken"
function ShoppingUtils.ValidateName(lists, name, exceptId)
    local clean = string.gsub(string.gsub(tostring(name or ""), "^%s+", ""), "%s+$", "")
    if clean == "" then
        return nil, "empty"
    end
    if #clean > ShoppingUtils.MAX_NAME_LENGTH then
        return nil, "long"
    end
    local other = ShoppingUtils.FindByName(lists, clean)
    if other and other.id ~= exceptId then
        return nil, "taken"
    end
    return clean, nil
end

---What to tell the player about a name that did not pass.
---@param reason string|nil
---@return string
function ShoppingUtils.ReasonText(reason)
    if reason == "empty" then
        return "Give the list a name."
    elseif reason == "long" then
        return string.format("A list name can be up to %d characters.", ShoppingUtils.MAX_NAME_LENGTH)
    elseif reason == "taken" then
        return "Another list already has that name."
    elseif reason == "full" then
        return string.format("There can be up to %d lists.", ShoppingUtils.MAX_LISTS)
    end
    return "That did not work."
end

---@param lists FurnishingCatalogShoppingList[]
---@return integer numItems furnishings on all the lists together
function ShoppingUtils.NumListed(lists)
    local numItems = 0
    for _, list in ipairs(lists) do
        numItems = numItems + #list.items
    end
    return numItems
end

---@param list FurnishingCatalogShoppingList
---@param itemId integer
---@return integer|nil index
function ShoppingUtils.IndexOf(list, itemId)
    for index, listedId in ipairs(list.items) do
        if listedId == itemId then
            return index
        end
    end
    return nil
end

---The lists in the order the "add to" prompt offers them: the active one first (the one an item
---was last put on), then the rest in their own order.
---@param lists FurnishingCatalogShoppingList[]
---@return FurnishingCatalogShoppingList[]
function ShoppingUtils.OfferOrder(lists)
    local ordered = {}
    for _, list in ipairs(lists) do
        if list.isActive then
            table.insert(ordered, 1, list)
        else
            ordered[#ordered + 1] = list
        end
    end
    return ordered
end

---What of the old store moves into the Shopping List add-on: every list with its name and item
---ids, in order, except the old default list while it is empty and still named Default (the
---store made it by itself; one the player renamed is his). Reads the store without changing it;
---anything not in the old shape is passed over.
---@param store any the old store, as saved
---@return { name: string, items: integer[] }[]
function ShoppingUtils.MovePlan(store)
    local plan = {}
    if type(store) ~= "table" or type(store.lists) ~= "table" then
        return plan
    end
    for _, list in ipairs(store.lists) do
        if type(list) == "table" and type(list.name) == "string" and list.name ~= "" then
            local items = {}
            for _, itemId in ipairs(type(list.items) == "table" and list.items or {}) do
                if type(itemId) == "number" then
                    items[#items + 1] = itemId
                end
            end
            local madeByStore = list.id == ShoppingUtils.OLD_DEFAULT_ID and ShoppingUtils.NameKey(list.name) == ShoppingUtils.NameKey(ShoppingUtils.OLD_DEFAULT_NAME)
            if #items > 0 or not madeByStore then
                plan[#plan + 1] = { name = list.name, items = items }
            end
        end
    end
    return plan
end

---What of a move plan has not moved yet, by the record of what has: per list (by NameKey), the
---item ids that are in the Shopping List add-on or were let go. A list not in the record is to
---move whole, even empty; a list in it, only its ids not in it. A list with nothing left is left
---out.
---@param plan { name: string, items: integer[] }[] MovePlan's
---@param moved table<string, table<integer, boolean>> the record
---@return { name: string, key: string, items: integer[], movedBefore: boolean }[]
function ShoppingUtils.MoveLeft(plan, moved)
    local left = {}
    for _, old in ipairs(plan) do
        local key = ShoppingUtils.NameKey(old.name)
        local done = moved[key]
        local items = {}
        for _, itemId in ipairs(old.items) do
            if not (done and done[itemId]) then
                items[#items + 1] = itemId
            end
        end
        if not done or #items > 0 then
            left[#left + 1] = { name = old.name, key = key, items = items, movedBefore = done ~= nil }
        end
    end
    return left
end

FC.ShoppingUtils = ShoppingUtils
