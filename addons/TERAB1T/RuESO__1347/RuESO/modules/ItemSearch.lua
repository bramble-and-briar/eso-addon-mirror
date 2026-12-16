--[[
    Item search by English names in every bag-slot text search: inventory,
    craft bag, banks, mail, trade, stores, quickslots, companion equipment.

    The native search runs on the client: the C++ background filter matches the
    localized names and reports bag/slot results, which ZO_TextSearchManager
    merges in OnBackgroundListFilterComplete. Matches by English name are added
    to the same result table right before the native ones are merged.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION

local ItemSearch = RuESO:NewModule("itemSearch", {
    options = { OPTION.ITEM_SEARCH },
    requiresDatabase = true,
})

-- Lowercase English names per bag slot (bagId -> slotIndex -> entry), checked
-- by item instance id so a keystroke does not build a link per slot. Bags with
-- non-reused slot ids (guild bank, craft bag) are capped and started over.
local MAX_SLOTS_PER_BAG = 2000
local slotNames = {}
local slotCounts = {}

local function GetSearchableName(bagId, slotIndex)
    local instanceId = GetItemInstanceId(bagId, slotIndex)
    if not instanceId then
        return nil
    end
    local bagNames = slotNames[bagId]
    if not bagNames then
        bagNames = {}
        slotNames[bagId] = bagNames
        slotCounts[bagId] = 0
    end
    local entry = bagNames[slotIndex]
    if entry and entry.instanceId == instanceId then
        return entry.name
    end
    local english = RuESO.modules.items.GetEnglishName(GetItemLink(bagId, slotIndex))
    local name = english and zo_strlower(english) or false
    if entry then
        entry.instanceId = instanceId
        entry.name = name
    else
        if slotCounts[bagId] >= MAX_SLOTS_PER_BAG then
            bagNames = {}
            slotNames[bagId] = bagNames
            slotCounts[bagId] = 0
        end
        bagNames[slotIndex] = { instanceId = instanceId, name = name }
        slotCounts[bagId] = slotCounts[bagId] + 1
    end
    return name
end

-- Store buyback entries are not bag slots: the native search reports them
-- under BAG_BUYBACK by entry index (1-based, see buyback_keyboard.lua), there
-- is no instance id, and links come from GetBuybackItemLink. The list holds a
-- few dozen entries, so names are cached by link.
local buybackNames = {}

local function GetBuybackSearchableName(entryIndex)
    local link = GetBuybackItemLink(entryIndex)
    local entry = buybackNames[entryIndex]
    if entry and entry.link == link then
        return entry.name
    end
    local english = RuESO.modules.items.GetEnglishName(link)
    local name = english and zo_strlower(english) or false
    if entry then
        entry.link = link
        entry.name = name
    else
        buybackNames[entryIndex] = { link = link, name = name }
    end
    return name
end

local function AddMatch(results, bagId, slotIndex)
    local bagResults = results[bagId]
    if not bagResults then
        bagResults = {}
        results[bagId] = bagResults
    end
    bagResults[slotIndex] = true
end

-- For tests: number of cached slots in a bag.
function ItemSearch.GetCachedSlotCount(bagId)
    return slotCounts[bagId] or 0
end

local function GetPrimaryKeys(descriptor)
    local primaryKeys = descriptor.primaryKeys
    if type(primaryKeys) == "function" then
        primaryKeys = primaryKeys()
    end
    return primaryKeys
end

-- Adds bag/slot pairs whose English item name contains the query.
local function AddEnglishMatches(manager, taskId)
    local context, filterTarget = manager:GetInProgressTaskInfoById(taskId)
    if filterTarget ~= BACKGROUND_LIST_FILTER_TARGET_BAG_SLOT then
        return
    end
    local contextSearch = manager.contextSearches[context]
    local descriptor = contextSearch and contextSearch.filterTargetDescriptors[filterTarget]
    if not descriptor then
        return
    end

    local query = zo_strlower(contextSearch.searchText)
    -- English names can only match queries containing Latin letters.
    if not query:find("[a-z]") then
        return
    end

    local results = contextSearch.searchResults[filterTarget]
    if not results then
        results = {}
        contextSearch.searchResults[filterTarget] = results
    end

    for _, bagId in ipairs(GetPrimaryKeys(descriptor)) do
        if bagId == BAG_BUYBACK then
            for entryIndex = 1, GetNumBuybackItems() do
                local name = GetBuybackSearchableName(entryIndex)
                if name and Util.Contains(name, query) then
                    AddMatch(results, bagId, entryIndex)
                end
            end
        else
            for slotIndex in ZO_IterateBagSlots(bagId) do
                local name = GetSearchableName(bagId, slotIndex)
                if name and Util.Contains(name, query) then
                    AddMatch(results, bagId, slotIndex)
                end
            end
        end
    end
end

function ItemSearch:Install()
    -- The native merge always runs: without it the search task never
    -- completes and the search hangs. Our error is raised after it.
    Hooks.Wrap(TEXT_SEARCH_MANAGER, "OnBackgroundListFilterComplete", function(original, self, taskId, ...)
        local ok, err = true, nil
        if RuESO:GetOption(OPTION.ITEM_SEARCH) then
            ok, err = Hooks.ProtectedCall(AddEnglishMatches, self, taskId)
        end
        original(self, taskId, ...)
        if not ok then
            error(err, 0)
        end
    end)
end
