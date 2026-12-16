-- BetterCharacterOverviewIndexActions.lua: item categories and the aggregate over every saved source, built in chunks on demand.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local Count = I.Count
local DebugLogger = I.DebugLogger
local FormatItemName = I.FormatItemName
local GameMs = I.GameMs
local GetFilterData = I.GetFilterData
local GetHouseDisplayName = I.GetHouseDisplayName
local GetLinkDisplayQuality = I.GetLinkDisplayQuality
local HOUSE_BANK_ORDINALS = I.HOUSE_BANK_ORDINALS
local HeapMB = I.HeapMB
local IsFurnitureVaultBag = I.IsFurnitureVaultBag
local Lower = I.Lower
local MemoryFigure = I.MemoryFigure
local MemoryLog = I.MemoryLog
local PoolMB = I.PoolMB
local SetName = I.SetName
local Trim = I.Trim
-- @imports end

local MATERIAL_TYPES = {}
local QUICKslot_TYPES = {}
local FURNISHING_TYPES = {}
local QUEST_TYPES = {}

local function AddType(target, constantName)
    local value = _G[constantName]
    if value ~= nil then
        target[value] = true
    end
end

for _, name in ipairs({
    "ITEMTYPE_BLACKSMITHING_MATERIAL",
    "ITEMTYPE_BLACKSMITHING_RAW_MATERIAL",
    "ITEMTYPE_CLOTHIER_MATERIAL",
    "ITEMTYPE_CLOTHIER_RAW_MATERIAL",
    "ITEMTYPE_WOODWORKING_MATERIAL",
    "ITEMTYPE_WOODWORKING_RAW_MATERIAL",
    "ITEMTYPE_JEWELRYCRAFTING_MATERIAL",
    "ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL",
    "ITEMTYPE_STYLE_MATERIAL",
    "ITEMTYPE_ARMOR_TRAIT",
    "ITEMTYPE_WEAPON_TRAIT",
    "ITEMTYPE_JEWELRY_TRAIT",
    "ITEMTYPE_REAGENT",
    "ITEMTYPE_POTION_BASE",
    "ITEMTYPE_POISON_BASE",
    "ITEMTYPE_ENCHANTING_RUNE_ASPECT",
    "ITEMTYPE_ENCHANTING_RUNE_ESSENCE",
    "ITEMTYPE_ENCHANTING_RUNE_POTENCY",
    "ITEMTYPE_INGREDIENT",
    "ITEMTYPE_RAW_MATERIAL",
}) do
    AddType(MATERIAL_TYPES, name)
end

-- Fallback for old snapshots created before filterType was stored.
for _, name in ipairs({
    "ITEMTYPE_POTION",
    "ITEMTYPE_POISON",
    "ITEMTYPE_FOOD",
    "ITEMTYPE_DRINK",
    "ITEMTYPE_SIEGE",
    "ITEMTYPE_AVA_REPAIR",
    "ITEMTYPE_REPAIR",
    "ITEMTYPE_CROWN_REPAIR",
}) do
    AddType(QUICKslot_TYPES, name)
end

AddType(FURNISHING_TYPES, "ITEMTYPE_FURNISHING")
AddType(QUEST_TYPES, "ITEMTYPE_QUEST_ITEM")

local function IsWeapon(item)
    return _G.ITEMTYPE_WEAPON ~= nil
        and item.itemType == ITEMTYPE_WEAPON
end

local function IsApparel(item)
    return (
        _G.ITEMTYPE_ARMOR ~= nil
        and item.itemType == ITEMTYPE_ARMOR
    ) or (
        _G.ITEMTYPE_COSTUME ~= nil
        and item.itemType == ITEMTYPE_COSTUME
    ) or (
        _G.ITEMTYPE_DISGUISE ~= nil
        and item.itemType == ITEMTYPE_DISGUISE
    )
end

local function IsFilterType(item, filterTypeName)
    local expected = _G[filterTypeName]
    if expected == nil then
        return false
    end

    local filterData = item.filterData or {}

    for index = 1, #filterData do
        if filterData[index] == expected then
            return true
        end
    end

    return false
end

local function IsMaterial(item)
    return IsFilterType(
        item,
        "ITEMFILTERTYPE_CRAFTING"
    ) or MATERIAL_TYPES[item.itemType] == true
end

local function IsSlottable(item)
    return IsFilterType(
        item,
        "ITEMFILTERTYPE_QUICKSLOT"
    ) or QUICKslot_TYPES[item.itemType] == true
end

local function IsFurnishing(item)
    return IsFilterType(
        item,
        "ITEMFILTERTYPE_FURNISHING"
    ) or FURNISHING_TYPES[item.itemType] == true
end

local function IsQuest(item)
    return IsFilterType(
        item,
        "ITEMFILTERTYPE_QUEST"
    ) or QUEST_TYPES[item.itemType] == true
end

local function IsEquipment(item)
    return IsWeapon(item) or IsApparel(item)
end

local function IsCompanion(item)
    return IsFilterType(
        item,
        "ITEMFILTERTYPE_COMPANION"
    )
end

local function IsSupplies(item)
    return item.equipType == EQUIP_TYPE_INVALID
        and not IsSlottable(item)
        and not IsMaterial(item)
        and not IsFurnishing(item)
        and not IsCompanion(item)
        and not IsQuest(item)
end

local function IsSpecificCategory(item)
    return IsSupplies(item)
        or IsMaterial(item)
        or IsSlottable(item)
        or IsFurnishing(item)
        or IsCompanion(item)
        or IsQuest(item)
        or IsEquipment(item)
end

local function MatchesCategory(item, key)
    if key == "currencies" then
        return false
    elseif key == "all" then
        return true
    elseif key == "supplies" then
        return IsSupplies(item)
    elseif key == "slottable" then
        return IsSlottable(item)
    elseif key == "furnishings" then
        return IsFurnishing(item)
    elseif key == "companion" then
        return IsCompanion(item)
    elseif key == "quest" then
        return IsQuest(item)
    elseif key == "weapons" then
        return IsWeapon(item)
    elseif key == "apparel" then
        return IsApparel(item)
    elseif key == "materials" then
        return IsMaterial(item)
    elseif key == "misc" then
        return not IsSpecificCategory(item)
    end

    return false
end

function BCO:CollectSources()
    local sources = {}
    local usedNames = {}

    -- sourceKey is a stable identifier ("char:<id>:backpack", "bank", ...)
    -- that the incremental index update uses to find the display name a
    -- source was aggregated under (see BCO:ApplySourceUpdate).
    local function AddSource(
        items,
        preferredName,
        kind,
        updated,
        uniqueSuffix,
        sourceKey
    )
        preferredName = Trim(preferredName)

        if preferredName == "" then
            preferredName = "Unknown Location"
        end

        local name = preferredName
        local normalizedName = Lower(name)

        if usedNames[normalizedName] then
            local suffix = uniqueSuffix
                or tostring(#sources + 1)

            name = string.format(
                "%s (%s)",
                preferredName,
                suffix
            )
            normalizedName = Lower(name)

            local duplicateIndex = 2

            while usedNames[normalizedName] do
                name = string.format(
                    "%s (%s-%d)",
                    preferredName,
                    suffix,
                    duplicateIndex
                )
                normalizedName = Lower(name)
                duplicateIndex = duplicateIndex + 1
            end
        end

        usedNames[normalizedName] = true
        sources[#sources + 1] = {
            items = items or {},
            name = name,
            kind = kind,
            updated = updated or 0,
            key = sourceKey,
        }
    end

    for characterId, character in pairs(
        self.savedVars.characters
    ) do
        local characterName = character.name
            or "Unknown Character"

        AddSource(
            character.backpack,
            characterName,
            "backpack",
            character.updated,
            nil,
            "char:" .. tostring(characterId) .. ":backpack"
        )

        AddSource(
            character.worn,
            characterName .. " (Equipped)",
            "equipped",
            character.updated,
            nil,
            "char:" .. tostring(characterId) .. ":worn"
        )
    end

    local bank = self.savedVars.shared.bank or {}

    AddSource(
        bank.items,
        "Bank",
        "bank",
        bank.updated,
        nil,
        "bank"
    )

    local storageRows = {}

    for storageKey, storage in pairs(
        self.savedVars.shared.storage or {}
    ) do
        if type(storage) == "table" then
            local bagId = storage.bagId
                or tonumber(storageKey)
            local ordinal = bagId
                and HOUSE_BANK_ORDINALS[bagId]
            local fallbackName

            if storage.isFurnitureVault
                or IsFurnitureVaultBag(bagId)
            then
                fallbackName = "Furnishing Vault"
            elseif ordinal then
                fallbackName = string.format(
                    "Housing Storage %d",
                    ordinal
                )
            else
                fallbackName = "Housing Storage"
            end

            local name = storage.name or fallbackName

            storageRows[#storageRows + 1] = {
                items = storage.items or {},
                name = name,
                sortName = Lower(name),
                updated = storage.updated or 0,
                bagId = bagId,
                ordinal = ordinal,
                isFurnitureVault =
                    storage.isFurnitureVault == true
                    or IsFurnitureVaultBag(bagId),
            }
        end
    end

    table.sort(storageRows, function(left, right)
        if left.isFurnitureVault
            ~= right.isFurnitureVault
        then
            return not left.isFurnitureVault
        end

        if (left.ordinal or 999)
            ~= (right.ordinal or 999)
        then
            return (left.ordinal or 999)
                < (right.ordinal or 999)
        end

        if left.sortName ~= right.sortName then
            return left.sortName < right.sortName
        end

        return tostring(left.bagId or "")
            < tostring(right.bagId or "")
    end)

    for index = 1, #storageRows do
        local storage = storageRows[index]
        local suffix

        if storage.isFurnitureVault then
            suffix = "Vault"
        elseif storage.ordinal then
            suffix = string.format(
                "Storage %d",
                storage.ordinal
            )
        else
            suffix = string.format(
                "Storage %d",
                index
            )
        end

        AddSource(
            storage.items,
            storage.name,
            "storage",
            storage.updated,
            suffix,
            "storage:" .. tostring(storage.bagId or index)
        )
    end

    local houseRows = {}

    for houseKey, house in pairs(
        self.savedVars.shared.houses or {}
    ) do
        if type(house) == "table" then
            local houseId = house.houseId
                or tonumber(houseKey)
                or 0

            -- Recompute from the live API so snapshots saved under an old
            -- nickname show the standard house name without a revisit.
            local name = houseId ~= 0
                and GetHouseDisplayName(houseId)
                or house.name
                or "House"

            houseRows[#houseRows + 1] = {
                items = house.items or {},
                name = name,
                sortName = Lower(name),
                updated = house.updated or 0,
                houseId = houseId,
            }
        end
    end

    table.sort(houseRows, function(left, right)
        if left.sortName ~= right.sortName then
            return left.sortName < right.sortName
        end

        return left.houseId < right.houseId
    end)

    for index = 1, #houseRows do
        local house = houseRows[index]

        AddSource(
            house.items,
            house.name,
            "house",
            house.updated,
            string.format("House %d", house.houseId),
            "house:" .. tostring(house.houseId)
        )
    end

    local listingRows = {}

    for listingKey, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table" then
            local name = listing.name or "Guild"

            listingRows[#listingRows + 1] = {
                items = listing.items or {},
                name = name,
                sortName = Lower(name),
                updated = listing.updated or 0,
                guildId = listing.guildId
                    or tonumber(listingKey)
                    or 0,
            }
        end
    end

    table.sort(listingRows, function(left, right)
        if left.sortName ~= right.sortName then
            return left.sortName < right.sortName
        end

        return left.guildId < right.guildId
    end)

    for index = 1, #listingRows do
        local listing = listingRows[index]

        AddSource(
            listing.items,
            string.format(
                "%s (Listed)",
                listing.name
            ),
            "guildStore",
            listing.updated,
            string.format(
                "Guild %d",
                listing.guildId
            ),
            "guild:" .. tostring(listing.guildId)
        )
    end

    return sources
end

-- One category per guild whose listings the index holds, for the rows under
-- ALL ITEMS: which items are listed at which trader. A guild's category key
-- is its source key ("guild:<id>") and its items are the ones the aggregate
-- holds under that source's display name, so the rows exist only while the
-- index does. The name counts listings as the trader does: one per listing,
-- whatever its stack.
---@return table[] categories { key, name, locationName }, in the sources' order
function BCO:GetGuildCategories()
    local categories = {}
    local sourceNames = self.sourceNamesByKey

    if not sourceNames then
        return categories
    end

    for listingKey, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table" then
            local guildId = listing.guildId
                or tonumber(listingKey)
                or 0
            local key = "guild:" .. tostring(guildId)
            local locationName = sourceNames[key]

            if locationName then
                local name = listing.name or "Guild"

                categories[#categories + 1] = {
                    key = key,
                    name = string.format(
                        "%s (%d Listed)",
                        name,
                        #(listing.entries or listing.items or {})
                    ),
                    locationName = locationName,
                    sortName = Lower(name),
                    guildId = guildId,
                }
            end
        end
    end

    table.sort(categories, function(left, right)
        if left.sortName ~= right.sortName then
            return left.sortName < right.sortName
        end

        return left.guildId < right.guildId
    end)

    return categories
end

-- Identifies one row of All Inventories: copies that are the same item to
-- the player share a row, wherever they are held.
--   A furnishing is its item id. A furnishing has no trait, enchantment or
--   wear, and the link of one placed in a house (GetPlacedFurnitureLink)
--   differs from the link of the same one in a bag, so the link cannot
--   tell two of them apart or together.
--   Anything else is its link without the two parts that say nothing
--   about the item: the link style up front and the condition or charges
--   field before the trailing one. Enchantment, trait, style, crafted or
--   reconstructed, bound and stolen all stay, so each is a row of its own.
--   A link in any other shape is its own row.
local function RowKey(itemLink)
    if GetItemLinkItemType
        and FURNISHING_TYPES[(GetItemLinkItemType(itemLink))]
        and GetItemLinkItemId
    then
        return "furnishing:"
            .. tostring(GetItemLinkItemId(itemLink))
    end

    local head, tail = string.match(
        itemLink,
        "^|H%d:item:([%d:]+):%d+:(%d+)|h"
    )

    if not head then
        return itemLink
    end

    return head .. ":" .. tail
end

-- item link -> row key for the links aggregated so far, so a row key costs
-- its API calls once per unique link rather than once per snapshot entry.
-- Released with the aggregate.
local rowKeyByLink = {}

function BCO:GetRowKey(itemLink)
    local key = rowKeyByLink[itemLink]

    if not key then
        key = RowKey(itemLink)
        rowKeyByLink[itemLink] = key
    end

    return key
end

-- Derives the display/classification data for one row from the first link
-- seen for it. Called once per row per index build; the result lives in
-- the aggregate.
local function BuildAggregateItem(key, itemLink)
    local itemType, specializedItemType = 0, 0

    if GetItemLinkItemType then
        itemType, specializedItemType =
            GetItemLinkItemType(itemLink)
    end

    local formattedName = FormatItemName(
        GetItemLinkName
            and GetItemLinkName(itemLink)
            or "Unknown Item"
    )

    return {
        key = key,
        itemLink = itemLink,
        itemId = GetItemLinkItemId
            and GetItemLinkItemId(itemLink)
            or 0,
        name = formattedName,
        normalizedName = Lower(formattedName),
        icon = GetItemLinkIcon
            and GetItemLinkIcon(itemLink)
            or "",
        quality = GetLinkDisplayQuality(
            itemLink,
            ITEM_DISPLAY_QUALITY_NORMAL
        ),
        itemType = itemType or 0,
        specializedItemType = specializedItemType or 0,
        equipType = GetItemLinkEquipType
            and GetItemLinkEquipType(itemLink)
            or EQUIP_TYPE_INVALID,
        filterData = GetFilterData(itemLink, nil, nil),
        setName = SetName(itemLink),
        totalCount = 0,
        locations = {},
        locationKinds = {},
    }
end

-- Marks the aggregate stale. The rebuild itself only runs while All
-- Inventories is on screen (see ScheduleIndexRebuild / EnsureIndex); every
-- other inventory change just flips this flag, so looting, banking and
-- crafting no longer re-aggregate the whole account catalog in the
-- background.
function BCO:MarkIndexDirty()
    self.indexDirty = true
end

-- Records that one snapshot source (a character bag, the bank, a storage
-- chest, a house, a guild's listings) changed. While the aggregate is
-- resident, the next EnsureIndex applies just that source's delta instead
-- of re-walking the whole account (see ApplySourceUpdate). With no resident
-- aggregate this degrades to MarkIndexDirty.
function BCO:MarkSourceDirty(sourceKey)
    -- No resident aggregate: the next open rebuilds everything anyway.
    if not self.indexReady and not self.indexBuilding then
        self.indexDirty = true
        return
    end

    -- Resident, or being built from the source tables captured when the
    -- build started: either way the delta can be applied afterwards.
    self.dirtySourceKeys = self.dirtySourceKeys or {}
    self.dirtySourceKeys[sourceKey] = true
    self.indexDirty = true
end

-- Drops the resident aggregate so its memory returns to the shared console
-- Lua pool. Called when Inventory closes; the next visit to All Inventories
-- rebuilds it in chunks. A warmed aggregate is roughly 2 KB per unique item
-- (views, search text and section caches included), so a multi-thousand
-- item account holds 10+ MB that is useless while All Inventories is closed and
-- that every other load screen then has to fit beside.
function BCO:ReleaseIndex()
    self.indexToken = self.indexToken + 1
    self.indexBuilding = false
    self.indexReady = false
    self.indexDirty = true
    self.dirtySourceKeys = nil
    self.aggregatedItems = {}
    self.filteredItems = {}
    self.sourceNamesByKey = nil
    rowKeyByLink = {}
end

-- Kept for callers that only want to release stale data.
function BCO:ReleaseIndexIfDirty()
    if self.indexDirty then
        self:ReleaseIndex()
    end
end

-- Clears every derived per-item cache that depends on the item's location
-- set. Called after a source delta changed the item's locations.
local function InvalidateItemLocationCaches(item)
    item.bcoViews = nil
    item.bcoSearchText = nil
    item.bcoPreviewSlotMiss = nil
    -- The row keeps bcoPreviewBagId/SlotIndex from the last preview; those
    -- may no longer be valid once the item moved.
    local data = item.bcoEntryData
    if data then
        data.bcoPreviewBagId = nil
        data.bcoPreviewSlotIndex = nil
    end
end

-- Adds one source's snapshot list into the aggregate under the given
-- display name. Shared by the full build and the incremental update.
local function AggregateSourceItems(aggregate, source)
    local items = source.items
    local name = source.name
    local kind = source.kind or "backpack"

    for index = 1, #items do
        local snapshot = items[index]
        local itemLink = snapshot and snapshot.itemLink

        if type(itemLink) == "string" and itemLink ~= "" then
            local key = BCO:GetRowKey(itemLink)
            local item = aggregate[key]

            if not item then
                item = BuildAggregateItem(key, itemLink)
                aggregate[key] = item
            end

            local count = snapshot.count or 1
            item.totalCount = item.totalCount + count
            item.locations[name] =
                (item.locations[name] or 0) + count
            item.locationKinds[name] = kind
            InvalidateItemLocationCaches(item)
        end
    end
end

-- Removes every contribution made under one location name. Items are left
-- in place even when this empties them, so a re-add of the same source
-- keeps their derived data and row objects; SweepEmptyAggregateItems drops
-- whatever is still empty afterwards.
local function RemoveLocationFromAggregate(aggregate, name)
    for _, item in pairs(aggregate) do
        local count = item.locations[name]

        if count then
            item.totalCount = item.totalCount - count
            item.locations[name] = nil
            item.locationKinds[name] = nil
            InvalidateItemLocationCaches(item)
        end
    end
end

local function SweepEmptyAggregateItems(aggregate)
    for key, item in pairs(aggregate) do
        if item.totalCount <= 0
            or next(item.locations) == nil
        then
            aggregate[key] = nil
        end
    end
end

-- Applies the pending per-source deltas to the resident aggregate. Returns
-- true when the incremental path handled everything, false when a full
-- rebuild is still required (a source was renamed, added or removed, or no
-- source keys were recorded).
function BCO:ApplySourceUpdate()
    local dirtyKeys = self.dirtySourceKeys
    local previousNames = self.sourceNamesByKey

    if not dirtyKeys or not previousNames then
        return false
    end

    Count("source updates")

    local sources = self:CollectSources()
    local sourcesByKey = {}
    local currentNames = {}

    for index = 1, #sources do
        local source = sources[index]

        if source.key then
            sourcesByKey[source.key] = source
            currentNames[source.key] = source.name
        end
    end

    -- A source appearing or disappearing (first scan of a new character,
    -- /bcoclear, a guild left) changes the duplicate-name suffixes, so the
    -- display names no longer line up; take the full rebuild in that case.
    for key, name in pairs(previousNames) do
        if currentNames[key] ~= name then
            return false
        end
    end

    for key in pairs(currentNames) do
        if previousNames[key] == nil then
            return false
        end
    end

    local aggregate = self.aggregatedItems

    for key in pairs(dirtyKeys) do
        local source = sourcesByKey[key]

        if source then
            RemoveLocationFromAggregate(aggregate, source.name)
        end
    end

    for key in pairs(dirtyKeys) do
        local source = sourcesByKey[key]

        if source then
            AggregateSourceItems(aggregate, source)
        end
    end

    SweepEmptyAggregateItems(aggregate)

    self.dirtySourceKeys = nil
    self.indexDirty = false
    self.filteredItems = {}
    return true
end

function BCO:StartIndexBuild(onComplete)
    Count("index builds")
    self.indexToken = self.indexToken + 1
    local token = self.indexToken

    local sources = self:CollectSources()
    local sourceIndex = 1
    local itemIndex = 1
    local aggregate = {}
    local sourceNames = {}

    for index = 1, #sources do
        local source = sources[index]

        if source.key then
            sourceNames[source.key] = source.name
        end
    end

    -- Only read while /bcolog is on: what the build cost.
    local logging = DebugLogger() ~= nil
    local startedMs = logging and GameMs() or 0
    local poolAtStart = logging and PoolMB() or nil
    local heapAtStart = logging and HeapMB() or nil
    local itemCount, entryCount, frameCount = 0, 0, 0

    -- Release the previous aggregate up front rather than holding two full
    -- copies while the new one builds. Snapshot changes that arrive while
    -- All Inventories is open are now applied incrementally, so a full
    -- rebuild only happens on the first open after All Inventories was closed,
    -- when there is nothing on screen to keep serving.
    self.aggregatedItems = {}
    self.filteredItems = {}
    self.dirtySourceKeys = nil
    self.indexDirty = false
    self.indexReady = false
    self.indexBuilding = true

    local function ProcessChunk()
        if token ~= BCO.indexToken then
            return
        end

        local processed = 0
        frameCount = frameCount + 1
        -- Each entry costs a few table lookups; unique links additionally
        -- cost roughly eight item-link API calls. 200 per frame keeps a
        -- multi-thousand item catalog to a handful of frames without
        -- approaching the console per-frame budget.
        local maximum = 200

        while processed < maximum and sourceIndex <= #sources do
            local source = sources[sourceIndex]
            local snapshot = source.items[itemIndex]

            if snapshot then
                local itemLink = snapshot.itemLink

                if type(itemLink) == "string"
                    and itemLink ~= ""
                then
                    local key = BCO:GetRowKey(itemLink)
                    local item = aggregate[key]

                    if not item then
                        item = BuildAggregateItem(
                            key,
                            itemLink
                        )
                        aggregate[key] = item
                        itemCount = itemCount + 1
                    end

                    entryCount = entryCount + 1

                    local count = snapshot.count or 1
                    item.totalCount = item.totalCount + count
                    item.locations[source.name] =
                        (item.locations[source.name] or 0)
                        + count
                    item.locationKinds[source.name] =
                        source.kind or "backpack"
                end

                itemIndex = itemIndex + 1
                processed = processed + 1
            else
                sourceIndex = sourceIndex + 1
                itemIndex = 1
            end
        end

        if sourceIndex <= #sources then
            zo_callLater(ProcessChunk, 0)
            return
        end

        BCO.aggregatedItems = aggregate
        BCO.filteredItems = {}
        BCO.sourceNamesByKey = sourceNames
        BCO.indexReady = true
        BCO.indexBuilding = false

        if logging then
            MemoryLog(
                "index built: %d items from %d entries over %d frames (%d ms); add-on pool %s -> %s MB, Lua heap %s -> %s MB",
                itemCount,
                entryCount,
                frameCount,
                GameMs() - startedMs,
                MemoryFigure(poolAtStart),
                MemoryFigure(PoolMB()),
                MemoryFigure(heapAtStart),
                MemoryFigure(HeapMB())
            )
        end

        if onComplete then
            onComplete()
        end

        -- A snapshot changed while the chunks were running; fold it in now
        -- (incrementally, if the source keys were recorded) rather than
        -- waiting for the next inventory event.
        if BCO.indexDirty and BCO.active then
            BCO:ScheduleIndexRebuild(0)
        end
    end

    ProcessChunk()
end

-- Builds or refreshes the aggregate when All Inventories needs it. Returns
-- true when the current aggregate is already usable.
function BCO:EnsureIndex()
    if self.indexReady and not self.indexDirty then
        return true
    end

    -- A build is already walking the sources; let it finish.
    if self.indexBuilding then
        return self.indexReady
    end

    -- Resident aggregate with known per-source changes: patch it in place.
    if self.indexReady and self:ApplySourceUpdate() then
        return true
    end

    self:StartIndexBuild(function()
        if BCO.active then
            BCO:RefreshActiveBCOList(true)
        end
    end)

    return self.indexReady
end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.IsFurnishing = IsFurnishing
I.MatchesCategory = MatchesCategory
