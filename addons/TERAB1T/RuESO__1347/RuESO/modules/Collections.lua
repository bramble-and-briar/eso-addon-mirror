--[[
    Set collections: set names in the menu and search by English names.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local Collections = RuESO:NewModule("collections", {
    options = { OPTION.COLLECTION_SEARCH, OPTION.COLLECTION_SETS },
    requiresDatabase = true,
})

local ITEM_SET_SEARCH_CONTEXT = "itemSetTextSearch"

local data

-- Sets whose English name contains the query (Latin letters only).
local function FindSetsByEnglishName(searchText)
    local query = zo_strlower(searchText)
    if not query:find("[a-z]") then
        return nil
    end
    local found = {}
    for setId, name in pairs(data.Sets) do
        if Util.Contains(zo_strlower(name), query) then
            found[setId] = true
        end
    end
    return found
end

local function AddEnglishMatches(manager, taskId)
    local context, filterTarget = manager:GetInProgressTaskInfoById(taskId)
    local contextSearch = context == ITEM_SET_SEARCH_CONTEXT and manager.contextSearches[context]
    if contextSearch and filterTarget == BACKGROUND_LIST_FILTER_TARGET_ITEM_SET_ID then
        local found = FindSetsByEnglishName(contextSearch.searchText)
        if found then
            local results = contextSearch.searchResults[filterTarget]
            if not results then
                results = {}
                contextSearch.searchResults[filterTarget] = results
            end
            for setId in pairs(found) do
                results[setId] = true
            end
        end
    end
end

local function InstallSearchHooks()
    -- The native merge always runs: without it the search task never
    -- completes and the search hangs. Our error is raised after it.
    Hooks.Wrap(TEXT_SEARCH_MANAGER, "OnBackgroundListFilterComplete", function(original, self, taskId, ...)
        local ok, err = true, nil
        if RuESO:GetOption(OPTION.COLLECTION_SEARCH) then
            ok, err = Hooks.ProtectedCall(AddEnglishMatches, self, taskId)
        end
        original(self, taskId, ...)
        if not ok then
            error(err, 0)
        end
    end)

    -- Item Set Browser: search by English name. "+" and "-" alone are its own
    -- filters (complete / incomplete sets) and are left to it.
    if ItemBrowserList and ItemBrowserList.ProcessItemEntry then
        local lowerNames = {}
        Hooks.Wrap(ItemBrowserList, "ProcessItemEntry", function(original, self, stringSearch, entryData, searchTerm, ...)
            if RuESO:GetOption(OPTION.COLLECTION_SEARCH) and entryData and type(searchTerm) == "string"
                and searchTerm ~= "+" and searchTerm ~= "-" then
                local setId = entryData.setId
                local lower = setId and lowerNames[setId]
                if lower == nil and setId then
                    local english = data.Sets[setId]
                    lower = english and zo_strlower(english) or false
                    lowerNames[setId] = lower
                end
                -- ItemBrowser passes a lowercased search term already.
                if lower and Util.Contains(lower, searchTerm) then
                    return true
                end
            end
            return original(self, stringSearch, entryData, searchTerm, ...)
        end)
    end
end

-- GetRawName is the sort key of the collection (two calls per comparison),
-- so composed names are kept per mode and set: one entry per set and mode,
-- no allocation on a hit. Cleared when the database changes.
local composedNames = {}

local function InstallMenuHooks()
    Hooks.Wrap(ZO_ItemSetCollectionData, "GetRawName", function(original, self, ...)
        local name = original(self, ...)
        local mode = RuESO:GetOption(OPTION.COLLECTION_SETS)
        if mode == MODE.RU then
            return name
        end
        local byMode = composedNames[mode]
        if not byMode then
            byMode = {}
            composedNames[mode] = byMode
        end
        local setId = self.itemSetId
        local composed = setId and byMode[setId]
        if not composed then
            composed = Util.Compose(mode, name, data.Sets[setId])
            if setId then
                byMode[setId] = composed
            end
        end
        return composed
    end)
end

local function RefreshUserInterface()
    ITEM_SET_COLLECTIONS_DATA_MANAGER:SortTopLevelCategories()
    ITEM_SET_COLLECTIONS_DATA_MANAGER:FireCallbacks("CollectionsUpdated")
end

function Collections:Install(fromOptionChange)
    data = RuESO.Database:GetData()
    InstallSearchHooks()
    InstallMenuHooks()
    -- The collection is sorted by Russian names before add-ons load. Re-sorting
    -- is slow, so it is done only when English comes first.
    local mode = RuESO:GetOption(OPTION.COLLECTION_SETS)
    if not fromOptionChange and (mode == MODE.EN or mode == MODE.ENRU) then
        RefreshUserInterface()
    end
end

function Collections:Refresh(key)
    data = RuESO.Database:GetData()
    composedNames = {}
    if key == OPTION.COLLECTION_SETS then
        RefreshUserInterface()
    end
end
