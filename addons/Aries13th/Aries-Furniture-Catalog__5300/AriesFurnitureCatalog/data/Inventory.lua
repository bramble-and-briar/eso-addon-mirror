local AFC = AriesFurnitureCatalog
local Data = AFC.Data
local Inventory = {}
AFC.Inventory = Inventory

local excludedHouseNames, excludedHouseIds = {}, {}

function Inventory.RefreshHouseExclusions()
    excludedHouseNames, excludedHouseIds = {}, {}
    for _, id in ipairs(AFC.savedVariables.ExcludedHouseIds or {}) do
        if IsCollectibleUnlocked(id) and GetCollectibleCategoryType(id) == COLLECTIBLE_CATEGORY_TYPE_HOUSE then
            -- IIfA reports raw collectible names, DecoTrack stores housing IDs.
            local name = GetCollectibleName(id)
            if name and name ~= "" then excludedHouseNames[name] = true end
            local houseId = GetCollectibleReferenceId(id)
            if houseId and houseId > 0 then excludedHouseIds[houseId] = true end
        end
    end
end

local function GetDecoTrackInfo(itemId)
    local total, locations = 0, {}
    -- Interop.GetCountsByItemId loses the container IDs needed for exclusions.
    -- BAG-prefixed keys are storage, not placed furniture. Items already includes bound items.
    for key, container in pairs(DecoTrack.Data.Houses) do
        local count = container.Items and container.Items[itemId]
        if count and count > 0 and not excludedHouseIds[tonumber(container.HouseId or key)] then
            total = total + count
            locations[#locations + 1] = { name = container.HouseName or tostring(key), count = count }
        end
    end
    return total, locations
end

local indexedDB, indexTime, itemLinkIndex

local function GetInventoryInsightInfo(itemId, itemLink)
    local inventoryInsight = IIfA
    itemLink = itemLink or Data.GetItemLink(itemId)
    local function queryInventory(link, normalize)
        if normalize and type(inventoryInsight.CheckLevelAndSubType) == "function" then
            local normalizeOk, normalizedLink = pcall(function()
                return inventoryInsight:CheckLevelAndSubType(link)
            end)
            if normalizeOk and type(normalizedLink) == "string" then
                link = normalizedLink
            end
        end
        local queryOk, result = pcall(function()
            return inventoryInsight:QueryAccountInventory(link)
        end)
        return queryOk and type(result) == "table" and result or nil
    end

    local function addQueryResults(info, total, locations)
        for _, location in ipairs(info and info.locations or {}) do
            local count = tonumber(location.itemsFound) or 0
            local excluded = IIFA_HOUSING_BAG_LOCATION ~= nil
                and location.bagLoc == IIFA_HOUSING_BAG_LOCATION
                and excludedHouseNames[location.name]
            if count > 0 and not excluded then
                total = total + count
                local existing
                for _, entry in ipairs(locations) do
                    if entry.name == location.name then
                        existing = entry
                        break
                    end
                end
                if existing then
                    existing.count = existing.count + count
                else
                    table.insert(locations, { name = location.name or "", count = count })
                end
            end
        end
        return total
    end

    local itemInfo = queryInventory(itemLink, true)
    -- IIfA's database can use a fully-qualified link as its key. A link
    -- synthesized from the base ItemId may therefore miss that entry. Index
    -- its stored links by ItemId and ask IIfA for every exact matching link.
    local database
    if type(inventoryInsight.GetInventoryDB) == "function" then
        local dbOk, result = pcall(function()
            return inventoryInsight:GetInventoryDB()
        end)
        if dbOk then database = result end
    end

    if type(database) == "table" then
        local now = GetFrameTimeSeconds()
        if indexedDB ~= database
            or indexTime == nil
            or now - indexTime >= 60 then
            local index = {}
            local function addLink(link)
                if type(link) ~= "string" then return end
                local storedItemId = tonumber(link:match(":item:(%d+):"))
                if storedItemId then
                    index[storedItemId] = index[storedItemId] or {}
                    table.insert(index[storedItemId], link)
                end
            end
            for key, storedItem in pairs(database) do
                addLink(type(storedItem) == "table" and storedItem.itemLink or nil)
                addLink(key)
            end
            indexedDB = database
            itemLinkIndex = index
            indexTime = now
        end

        local total, locations = 0, {}
        local seenLinks = {}
        for _, storedLink in ipairs((itemLinkIndex or {})[tonumber(itemId)] or {}) do
            if not seenLinks[storedLink] then
                seenLinks[storedLink] = true
                local storedItemInfo = queryInventory(storedLink, false)
                if not storedItemInfo then
                    storedItemInfo = queryInventory(string.gsub(storedLink, "H0", "H1", 1), false)
                end
                total = addQueryResults(storedItemInfo, total, locations)
            end
        end
        if total > 0 then
            return total, locations
        end
    end

    local total, locations = 0, {}
    total = addQueryResults(itemInfo, total, locations)
    if total == 0 and itemInfo then
        -- If the generated link resolved to an empty result, retry using H1.
        local alternateLink = string.gsub(itemLink, "H0", "H1", 1)
        local alternateInfo = queryInventory(alternateLink, true)
        total = addQueryResults(alternateInfo, total, locations)
    end
    return total, locations
end

-- Order defines the automatic preference when no explicit choice is available.
local providers = {
    {
        name = "DecoTrack",
        available = function()
            return type(DecoTrack) == "table" and type(DecoTrack.Data) == "table"
                and type(DecoTrack.Data.Houses) == "table"
        end,
        query = GetDecoTrackInfo,
    },
    {
        name = "Inventory Insight",
        available = function()
            return type(IIfA) == "table" and type(IIfA.QueryAccountInventory) == "function"
        end,
        query = GetInventoryInsightInfo,
    },
}

local available, choices, active = {}, {}, nil
local OFF = "off"

function Inventory.Init()
    Inventory.RefreshHouseExclusions()
    available, choices = {}, {}
    for _, provider in ipairs(providers) do
        if provider.available() then
            available[provider.name] = provider
            choices[#choices + 1] = provider.name
        end
    end
    local saved = AFC.savedVariables.InventorySource
    if saved ~= OFF then
        active = available[saved] or available[choices[1]]
    else
        active = nil
    end

    -- Preserve the existing safeguard for IIfA versions that scan visitors' homes.
    if available["Inventory Insight"] and type(IIfA.RescanHouse) == "function" then
        local rescan = IIfA.RescanHouse
        function IIfA:RescanHouse(...)
            if active ~= available["Inventory Insight"] or IsOwnerOfCurrentHouse() then
                return rescan(self, ...)
            end
        end
    end
end

function Inventory.GetChoices()
    local labels, values = { GetString(SI_NAME__AFC__MENU__INVENTORY_OFF) }, { OFF }
    for _, name in ipairs(choices) do
        labels[#labels + 1] = name
        values[#values + 1] = name
    end
    return labels, values, choices[1] or OFF
end

function Inventory.GetSource()
    return active and active.name or OFF
end

function Inventory.SetSource(value)
    active = available[value]
    AFC.savedVariables.InventorySource = Inventory.GetSource()
end

function Inventory.IsEnabled()
    return active ~= nil
end

function Inventory.GetItemInfo(itemId, itemLink)
    if active then return active.query(itemId, itemLink) end
end
