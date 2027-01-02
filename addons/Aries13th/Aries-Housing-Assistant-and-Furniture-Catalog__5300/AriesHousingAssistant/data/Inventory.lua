local AHA = AriesHousingAssistant
local Data = AHA.Data
local Inventory = {}
local decoTrack, inventoryInsight
AHA.Inventory = Inventory

local excludedHouseNames, excludedHouseIds = {}, {}

function Inventory.RefreshHouseExclusions()
    excludedHouseNames, excludedHouseIds = {}, {}
    for _, id in ipairs(AHA.serverSettings.excludedHouses or {}) do
        if IsCollectibleUnlocked(id) and GetCollectibleCategoryType(id) == COLLECTIBLE_CATEGORY_TYPE_HOUSE then
            -- IIfA reports raw collectible names, DecoTrack stores housing IDs.
            local name = GetCollectibleName(id)
            if name and name ~= "" then excludedHouseNames[name] = true end
            local houseId = GetCollectibleReferenceId(id)
            if houseId and houseId > 0 then excludedHouseIds[houseId] = true end
        end
    end
end

local function GetDecoTrackInfo(itemId, _, includeExcluded)
    local total, locations = 0, {}
    local boundCount, unboundCount = 0, 0
    -- Interop.GetCountsByItemId loses the container IDs needed for exclusions.
    -- BAG-prefixed keys are storage, not placed furniture. Items already includes bound items.
    for key, container in pairs(decoTrack.Data.Houses) do
        local count = container.Items and container.Items[itemId]
        if count and count > 0 and (includeExcluded or not excludedHouseIds[tonumber(container.HouseId or key)]) then
            total = total + count
            -- Current DecoTrack scans explicitly record zero for unbound stacks.
            local bound = container.BoundItems and container.BoundItems[itemId]
            local unbound = 0
            if type(bound) == "number" and bound >= 0 and bound <= count then
                unbound = count - bound
            else
                bound = 0
            end
            boundCount = boundCount + bound
            unboundCount = unboundCount + unbound
            locations[#locations + 1] = {
                name = container.HouseName or tostring(key), count = count,
                boundCount = bound, unboundCount = unbound,
            }
        end
    end
    return total, locations, boundCount, unboundCount
end

local indexedDB, indexTime, itemLinkIndex

local function GetInventoryInsightInfo(itemId, itemLink, includeExcluded)
    itemLink = itemLink or Data.GetItemLink(itemId)
    local function QueryInventory(link, normalize)
        if normalize and type(inventoryInsight.CheckLevelAndSubType) == "function" then
            local normalizedLink = inventoryInsight:CheckLevelAndSubType(link)
            if type(normalizedLink) == "string" then link = normalizedLink end
        end
        local result = inventoryInsight:QueryAccountInventory(link)
        return type(result) == "table" and result or nil
    end

    local total, locations = 0, {}
    local boundCount, unboundCount = 0, 0
    local function AddQueryResults(info, storedLink)
        if not info or not info.locations then return end
        -- Only classify actual inventory links, never a generic catalog link.
        local link = storedLink or info.link
        local isBound
        if type(link) == "string" and link:find(":item:", 1, true) then
            isBound = IsItemLinkBound(link)
        end
        for _, location in ipairs(info.locations) do
            local count = tonumber(location.itemsFound) or 0
            local excluded = not includeExcluded and IIFA_HOUSING_BAG_LOCATION ~= nil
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
                if not existing then
                    existing = { name = location.name or "", count = 0, boundCount = 0, unboundCount = 0 }
                    locations[#locations + 1] = existing
                end
                existing.count = existing.count + count
                if isBound == true then
                    existing.boundCount = existing.boundCount + count
                    boundCount = boundCount + count
                elseif isBound == false then
                    existing.unboundCount = existing.unboundCount + count
                    unboundCount = unboundCount + count
                end
            end
        end
    end

    -- IIfA's database can use a fully-qualified link as its key. A link
    -- synthesized from the base ItemId may therefore miss that entry. Index
    -- its stored links by ItemId and ask IIfA for every exact matching link.
    local database
    if type(inventoryInsight.GetInventoryDB) == "function" then
        database = inventoryInsight:GetInventoryDB()
    end

    if type(database) == "table" then
        local now = GetFrameTimeSeconds()
        if indexedDB ~= database or indexTime == nil or now - indexTime >= 60 then
            local index = {}
            local function AddLink(link)
                if type(link) ~= "string" then return end
                local storedItemId = tonumber(link:match(":item:(%d+):"))
                if storedItemId then
                    index[storedItemId] = index[storedItemId] or {}
                    index[storedItemId][link] = true
                end
            end
            for key, storedItem in pairs(database) do
                AddLink(type(storedItem) == "table" and storedItem.itemLink or nil)
                AddLink(key)
            end
            indexedDB = database
            itemLinkIndex = index
            indexTime = now
        end

        local links = itemLinkIndex[tonumber(itemId)]
        if links then
            for storedLink in pairs(links) do
                local storedItemInfo = QueryInventory(storedLink, false)
                if not storedItemInfo then
                    local alternate = storedLink:gsub("H0", "H1", 1)
                    if alternate ~= storedLink and not links[alternate] then
                        storedItemInfo = QueryInventory(alternate, false)
                    end
                end
                AddQueryResults(storedItemInfo, storedLink)
            end
        end
        if total > 0 then
            return total, locations, boundCount, unboundCount
        end
    end

    local itemInfo = QueryInventory(itemLink, true)
    AddQueryResults(itemInfo)
    if total == 0 and itemInfo then
        -- If the generated link resolved to an empty result, retry using H1.
        local alternateLink = string.gsub(itemLink, "H0", "H1", 1)
        local alternateInfo = QueryInventory(alternateLink, true)
        AddQueryResults(alternateInfo)
    end
    return total, locations, boundCount, unboundCount
end

-- Order defines the automatic preference when no explicit choice is available.
local providers = {
    {
        name = "DecoTrack",
        available = function()
            return type(decoTrack) == "table"
                and type(decoTrack.Data) == "table"
                and type(decoTrack.Data.Houses) == "table"
        end,
        query = GetDecoTrackInfo,
    },
    {
        name = "Inventory Insight",
        available = function()
            return type(inventoryInsight) == "table" and type(inventoryInsight.QueryAccountInventory) == "function"
        end,
        query = GetInventoryInsightInfo,
    },
}

local available, choices, active = {}, {}, nil
local OFF = "off"

function Inventory.Init()
    decoTrack = rawget(_G, "DecoTrack")
    inventoryInsight = rawget(_G, "IIfA")
    Inventory.RefreshHouseExclusions()
    available, choices = {}, {}
    for _, provider in ipairs(providers) do
        if provider.available() then
            available[provider.name] = provider
            choices[#choices + 1] = provider.name
        end
    end
    local saved = AHA.settings.inventory.InventorySource
    if saved ~= OFF then
        active = available[saved] or available[choices[1]]
    else
        active = nil
    end

    -- Preserve the existing safeguard for IIfA versions that scan visitors' homes.
    if available["Inventory Insight"] and type(inventoryInsight.RescanHouse) == "function" then
        local rescan = inventoryInsight.RescanHouse
        function inventoryInsight:RescanHouse(...)
            if active ~= available["Inventory Insight"] or IsOwnerOfCurrentHouse() then
                return rescan(self, ...)
            end
        end
    end
end

function Inventory.GetChoices()
    local labels, values = { GetString(SI_NAME__AHA__MENU__INVENTORY_OFF) }, { OFF }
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
    AHA.settings.inventory.InventorySource = Inventory.GetSource()
end

function Inventory.IsEnabled()
    return active ~= nil
end

-- Unknown binding contributes only to the total. The first two results keep their original meaning.
function Inventory.GetItemInfo(itemId, itemLink, includeExcluded)
    if active then return active.query(itemId, itemLink, includeExcluded) end
end

function Inventory.GetItemCount(itemId, itemLink, binding, includeExcluded)
    local total, _, bound, unbound = Inventory.GetItemInfo(itemId, itemLink, includeExcluded)
    if binding == "bound" then return bound end
    if binding == "unbound" then return unbound end
    return total
end
