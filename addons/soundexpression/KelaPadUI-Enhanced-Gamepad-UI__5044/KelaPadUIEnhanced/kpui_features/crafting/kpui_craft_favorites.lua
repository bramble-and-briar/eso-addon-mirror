local KelaPadUI = KelaPadUI

-- Crafting favorites: what a player marks with L3 at a crafting station, and the
-- bag lookup that turns a saved favorite back into station slots. Only item IDs
-- are stored, in KelaPadUIEnhanced_SV.craftFavorites[station]. Names, bag numbers
-- and slot numbers change between sessions, so they are never stored. The table
-- is account-wide like the other add-on data, so every character shares it.
--
-- Provisioning keeps a set: craftFavorites.provisioning[resultItemId] = true.
-- Alchemy keeps an ordered list of combinations, each one
-- { solvent = itemId, reagents = { itemId, itemId[, itemId] } }, with the reagent
-- IDs sorted so that one combination has one key. A combination also keeps the
-- item link of what it makes (product), which only names the favorite in the list.
-- Enchanting uses the same list: the potency rune is the solvent field and the essence
-- and aspect runes are the two reagents.
KelaPadUI.CraftFavorites = {}

local function GetStationStore(station)
    if type(KelaPadUIEnhanced_SV) ~= "table" then
        return nil
    end
    if type(KelaPadUIEnhanced_SV.craftFavorites) ~= "table" then
        KelaPadUIEnhanced_SV.craftFavorites = {}
    end
    local stations = KelaPadUIEnhanced_SV.craftFavorites
    if type(stations[station]) ~= "table" then
        stations[station] = {}
    end
    return stations[station]
end

-- True when the item ID is a favorite at that station (for example "provisioning").
function KelaPadUI.CraftFavorites.IsFavorite(station, itemId)
    local store = GetStationStore(station)
    return store ~= nil and type(itemId) == "number" and store[itemId] == true
end

-- Adds the item ID when it is not a favorite, removes it when it is.
-- Returns true when the item is a favorite afterwards.
function KelaPadUI.CraftFavorites.Toggle(station, itemId)
    local store = GetStationStore(station)
    if not store or type(itemId) ~= "number" then
        return false
    end
    if store[itemId] then
        store[itemId] = nil
        return false
    end
    store[itemId] = true
    return true
end

-- The WritCycleOwnsLeftStick check: the crafting advisor binds L3 to cycle writs on
-- the crafting scenes, but only while two or more writs are active. Favorites give
-- the key back to it then.
function KelaPadUI.CraftFavorites.WritCycleOwnsLeftStick()
    local quests = CRAFT_ADVISOR_MANAGER and CRAFT_ADVISOR_MANAGER.questMasterList
    return type(quests) == "table" and #quests > 1
end

-- A combination from a solvent and two or three distinct reagents, or nil. The
-- reagent IDs are copied and sorted, so the same ingredients always give the same
-- combination whatever order they were slotted in.
function KelaPadUI.CraftFavorites.MakeCombo(solventId, reagentIds)
    if type(solventId) ~= "number" or type(reagentIds) ~= "table" then
        return nil
    end
    local reagents = {}
    local seen = { [solventId] = true }
    for _, itemId in ipairs(reagentIds) do
        if type(itemId) ~= "number" or seen[itemId] then
            return nil
        end
        seen[itemId] = true
        reagents[#reagents + 1] = itemId
    end
    if #reagents < 2 or #reagents > 3 then
        return nil
    end
    table.sort(reagents)
    return { solvent = solventId, reagents = reagents }
end

-- Stored entries are checked when read, so a damaged entry is skipped, not used.
local function IsValidCombo(combo)
    if type(combo) ~= "table" or type(combo.solvent) ~= "number" or type(combo.reagents) ~= "table" then
        return false
    end
    local count = #combo.reagents
    if count < 2 or count > 3 then
        return false
    end
    for _, itemId in ipairs(combo.reagents) do
        if type(itemId) ~= "number" then
            return false
        end
    end
    return true
end

local function ComboKey(combo)
    local reagents = {}
    for index, itemId in ipairs(combo.reagents) do
        reagents[index] = itemId
    end
    table.sort(reagents)
    return combo.solvent .. ":" .. table.concat(reagents, ":")
end

KelaPadUI.CraftFavorites.ComboKey = ComboKey

-- The saved combinations for a station, in the order they were added.
function KelaPadUI.CraftFavorites.GetCombos(station)
    local combos = {}
    local store = GetStationStore(station)
    if store then
        for _, combo in ipairs(store) do
            if IsValidCombo(combo) then
                combos[#combos + 1] = combo
            end
        end
    end
    return combos
end

-- The index of a saved combination in the station's stored list, or nil.
function KelaPadUI.CraftFavorites.FindCombo(station, combo)
    local store = GetStationStore(station)
    if not store or not IsValidCombo(combo) then
        return nil
    end
    local key = ComboKey(combo)
    for index, stored in ipairs(store) do
        if IsValidCombo(stored) and ComboKey(stored) == key then
            return index
        end
    end
    return nil
end

-- A product link is kept only as the game's own item link text. Anything that is
-- not a non-empty string is dropped, so a damaged value never reaches a name lookup.
local function CleanProductLink(link)
    if type(link) == "string" and link ~= "" then
        return link
    end
    return nil
end

-- Saves a combination at the end of the list, with the link of the item it makes
-- when that is known (used to name the favorite). Returns false when it is saved already.
function KelaPadUI.CraftFavorites.AddCombo(station, combo, productLink)
    local store = GetStationStore(station)
    if not store or not IsValidCombo(combo) or KelaPadUI.CraftFavorites.FindCombo(station, combo) then
        return false
    end
    local reagents = {}
    for index, itemId in ipairs(combo.reagents) do
        reagents[index] = itemId
    end
    store[#store + 1] = { solvent = combo.solvent, reagents = reagents, product = CleanProductLink(productLink) }
    return true
end

-- Fills in the product link of a saved combination that was saved without one.
function KelaPadUI.CraftFavorites.SetComboProduct(station, combo, productLink)
    local store = GetStationStore(station)
    local index = store and KelaPadUI.CraftFavorites.FindCombo(station, combo)
    local link = CleanProductLink(productLink)
    if index and link and not CleanProductLink(store[index].product) then
        store[index].product = link
    end
end

-- The name of the item a saved combination makes, or nil when none was saved.
function KelaPadUI.CraftFavorites.ComboProductName(combo)
    local link = CleanProductLink(combo.product)
    if not link then
        return nil
    end
    local name = GetItemLinkName(link)
    if name == nil or name == "" then
        return nil
    end
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

-- Removes a saved combination. Returns true when one was removed.
function KelaPadUI.CraftFavorites.RemoveCombo(station, combo)
    local store = GetStationStore(station)
    local index = store and KelaPadUI.CraftFavorites.FindCombo(station, combo)
    if index then
        table.remove(store, index)
        return true
    end
    return false
end

-- The item IDs of a combination, solvent first.
function KelaPadUI.CraftFavorites.ComboItemIds(combo)
    local itemIds = { combo.solvent }
    for _, itemId in ipairs(combo.reagents) do
        itemIds[#itemIds + 1] = itemId
    end
    return itemIds
end

-- The bags a station draws ingredients from: the same bags as its own inventory list.
local INGREDIENT_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }

-- Maps each ingredient item ID in the bags to its first bag slot, with the total of every
-- stack of it in `total`. It reads every bag once, so call it when a screen redraws or a
-- recall starts, never per frame.
function KelaPadUI.CraftFavorites.IndexIngredientBags()
    local index = {}
    for _, bagId in ipairs(INGREDIENT_BAGS) do
        for slotIndex in ZO_IterateBagSlots(bagId) do
            local itemId = GetItemId(bagId, slotIndex)
            if itemId and itemId > 0 then
                local stack = GetSlotStackSize(bagId, slotIndex)
                local place = index[itemId]
                if place then
                    place.total = place.total + stack
                else
                    index[itemId] = { bagId = bagId, slotIndex = slotIndex, total = stack }
                end
            end
        end
    end
    return index
end

-- How many times a product's mix can be made from the bags: the smallest total among its
-- items. `cap(product, index)` is the station's own limit, when it has one (nil for none);
-- the station makes one at a time while it does not know every trait or rune.
function KelaPadUI.CraftFavorites.CraftableCount(product, index, cap)
    local count
    for _, itemId in ipairs(KelaPadUI.CraftFavorites.ComboItemIds(product.combo)) do
        local place = index[itemId]
        local have = place and place.total or 0
        if count == nil or have < count then
            count = have
        end
    end
    count = count or 0
    local limit = count > 0 and cap and cap(product, index) or nil
    if limit and limit < count then
        count = limit
    end
    return count
end

-- Looks each item of a combination up in the bags. The result lists the bag slots
-- to place (solvent first, then reagents), the item IDs not in the bags, and the
-- item IDs that cannot go into the station yet. `canAddItem(bagId, slotIndex)` is
-- the station's own check (solvent rank, reagent type), and `maxReagents` is the
-- number of reagent slots the station has now. Nothing is changed here.
function KelaPadUI.CraftFavorites.CheckCombo(combo, index, canAddItem, maxReagents)
    local result = { slots = {}, missing = {}, unusable = {} }
    for position, itemId in ipairs(KelaPadUI.CraftFavorites.ComboItemIds(combo)) do
        local place = index[itemId]
        if not place then
            result.missing[#result.missing + 1] = itemId
        else
            local tooManyReagents = position > 1 and position - 1 > maxReagents
            if tooManyReagents or not canAddItem(place.bagId, place.slotIndex) then
                result.unusable[#result.unusable + 1] = itemId
            else
                result.slots[#result.slots + 1] = place
            end
        end
    end
    result.ok = #result.missing == 0 and #result.unusable == 0
    return result
end

-- An item link that carries only the item ID; the other fields stay at zero.
local function LinkForItemId(itemId)
    return "|H1:item:" .. itemId .. string.rep(":0", 20) .. "|h|h"
end

KelaPadUI.CraftFavorites.LinkForItemId = LinkForItemId

-- The name of an item from its ID alone, so a missing ingredient can still be named.
-- When the game does not name the link, the bag slot's name is used, if there is one.
function KelaPadUI.CraftFavorites.ItemName(itemId, place)
    local name = GetItemLinkName(LinkForItemId(itemId))
    if (name == nil or name == "") and place then
        name = GetItemName(place.bagId, place.slotIndex)
    end
    if name == nil or name == "" then
        return GetString(KELA_CRAFT_FAVORITE_UNKNOWN_ITEM)
    end
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

-- The names of a list of item IDs, in the same order.
function KelaPadUI.CraftFavorites.ItemNames(itemIds, index)
    local names = {}
    for position, itemId in ipairs(itemIds) do
        names[position] = KelaPadUI.CraftFavorites.ItemName(itemId, index[itemId])
    end
    return names
end
