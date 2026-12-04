-- BetterCharacterOverviewRowActions.lua: search tokens, source filters, list templates, section headers and location rows.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local CharacterName = I.CharacterName
local Count = I.Count
local IsFurnishing = I.IsFurnishing
local Lower = I.Lower
local MatchesCategory = I.MatchesCategory
local Trim = I.Trim
-- @imports end

local function ItemSearchText(item)
    -- rawget: filtered views read other fields through their aggregate item,
    -- but the search text depends on the view's own location set.
    local cached = rawget(item, "bcoSearchText")

    if cached then
        return cached
    end

    local parts = {
        item.name or "",
        item.setName or "",
    }

    for locationName in pairs(
        item.locations or {}
    ) do
        parts[#parts + 1] = locationName
    end

    item.bcoSearchText = Lower(
        table.concat(parts, " ")
    )

    return item.bcoSearchText
end

-- Splits a search string into lowercase tokens once per list refresh so the
-- per-item test is a handful of plain finds rather than a gmatch each time.
local function SearchTokens(searchText)
    searchText = Trim(searchText)

    if searchText == "" then
        return nil
    end

    local tokens = {}

    for token in searchText:gmatch("%S+") do
        tokens[#tokens + 1] = token
    end

    if #tokens == 0 then
        return nil
    end

    return tokens
end

local function ItemMatchesTokens(item, tokens)
    if not tokens then
        return true
    end

    local itemText = ItemSearchText(item)

    for index = 1, #tokens do
        if not itemText:find(tokens[index], 1, true) then
            return false
        end
    end

    return true
end

function BCO:GetInventoryFilter()
    return self.inventoryFilters[
        self.inventoryFilterIndex
    ] or self.inventoryFilters[1]
end

function BCO:GetInventoryFilterKey()
    local filter = self:GetInventoryFilter()
    return filter and filter.key or "all"
end

function BCO:GetInventoryFilterKeybindName()
    local filter = self:GetInventoryFilter()
    return filter and filter.keybindName or "All"
end

local function InferLocationKind(name)
    local lowered = Lower(name)

    if lowered == "bank" then
        return "bank"
    elseif lowered:sub(-11) == " (equipped)" then
        return "equipped"
    end

    return "backpack"
end

local function LocationMatchesInventoryFilter(
    locationKind,
    filterKey
)
    if filterKey == "all" then
        return true
    elseif filterKey == "bank" then
        return locationKind == "bank"
    elseif filterKey == "backpack" then
        return locationKind == "backpack"
            or locationKind == "equipped"
    elseif filterKey == "storage" then
        return locationKind == "storage"
            or locationKind == "house"
    elseif filterKey == "listings" then
        return locationKind == "guildStore"
    end

    return true
end

-- Returns the item as seen through the Square source filter. For "All" the
-- aggregate item is used directly. For other filters a small view table
-- carrying only the filtered location fields is created once per item and
-- cached on it; every other field reads through to the aggregate item via
-- __index. This replaces a full 16-field deep copy of every item on every
-- list refresh and every category search check.
local function BuildInventoryFilteredItem(
    item,
    filterKey
)
    if filterKey == "all" then
        return item
    end

    local views = item.bcoViews

    if views then
        local cached = views[filterKey]

        if cached ~= nil then
            return cached or nil
        end
    else
        views = {}
        item.bcoViews = views
    end

    local locations = {}
    local locationKinds = {}
    local totalCount = 0

    for name, count in pairs(item.locations or {}) do
        local locationKind = item.locationKinds
            and item.locationKinds[name]
            or InferLocationKind(name)

        if LocationMatchesInventoryFilter(
            locationKind,
            filterKey
        ) then
            locations[name] = count
            locationKinds[name] = locationKind
            totalCount = totalCount + (count or 0)
        end
    end

    if totalCount <= 0 then
        views[filterKey] = false
        return nil
    end

    local view = setmetatable({
        totalCount = totalCount,
        locations = locations,
        locationKinds = locationKinds,
    }, { __index = item })

    views[filterKey] = view
    return view
end

-- A guild's category (IndexActions, GetGuildCategories) is keyed by its
-- source key.
local function IsGuildCategoryKey(categoryKey)
    return type(categoryKey) == "string"
        and categoryKey:sub(1, 6) == "guild:"
end

---@return table|nil category the guild category with that key, while the index holds its listings
function BCO:FindGuildCategory(categoryKey)
    if not IsGuildCategoryKey(categoryKey) then
        return nil
    end

    local guildCategories = self:GetGuildCategories()

    for index = 1, #guildCategories do
        if guildCategories[index].key == categoryKey then
            return guildCategories[index]
        end
    end

    return nil
end

-- The guild rows show where a listing shows: under All and under Listed.
function BCO:ShowsGuildCategories()
    local filterKey = self:GetInventoryFilterKey()

    return filterKey == "all" or filterKey == "listings"
end

---@return string|nil name the category's name: one of BCO.categories or a guild's
function BCO:GetCategoryName(categoryKey)
    for index = 1, #self.categories do
        if self.categories[index].key == categoryKey then
            return self.categories[index].name
        end
    end

    local guildCategory = self:FindGuildCategory(categoryKey)

    return guildCategory and guildCategory.name or nil
end

-- The item as one guild's listings hold it: that guild's count and that one
-- location, every other field read through to the aggregate item. nil when
-- the guild lists none. A hit is kept with the item's other views, so its
-- row object is reused across refreshes; a miss is one lookup and kept
-- nowhere.
local function BuildGuildListedItem(item, guildCategory)
    local locationName = guildCategory.locationName
    local count = item.locations
        and item.locations[locationName]

    if not count or count <= 0 then
        return nil
    end

    local views = item.bcoViews

    if not views then
        views = {}
        item.bcoViews = views
    end

    local view = views[guildCategory.key]

    if not view then
        view = setmetatable({
            totalCount = count,
            locations = { [locationName] = count },
            locationKinds = { [locationName] = "guildStore" },
        }, { __index = item })

        views[guildCategory.key] = view
    end

    return view
end

function BCO:HasStorageSnapshots()
    for _, storage in pairs(
        self.savedVars.shared.storage or {}
    ) do
        if type(storage) == "table"
            and (storage.updated or 0) > 0
        then
            return true
        end
    end

    for _, house in pairs(
        self.savedVars.shared.houses or {}
    ) do
        if type(house) == "table"
            and (house.updated or 0) > 0
        then
            return true
        end
    end

    return false
end

function BCO:HasListingSnapshots()
    for _, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table"
            and (listing.updated or 0) > 0
        then
            return true
        end
    end

    return false
end

-- One pass over the aggregate that reports which categories have at least
-- one item matching the current source filter and search text. Replaces
-- ten separate full scans (one per category) during a search.
function BCO:ComputeCategorySearchHits(searchText)
    local filterKey = self:GetInventoryFilterKey()
    local tokens = SearchTokens(searchText)
    local hits = {}
    local categories = self.categories
    local guildCategories = self:ShowsGuildCategories()
        and self:GetGuildCategories()
        or {}
    local remaining = #guildCategories

    for index = 1, #categories do
        if categories[index].key ~= "currencies" then
            remaining = remaining + 1
        end
    end

    for _, item in pairs(self.aggregatedItems) do
        local filteredItem =
            BuildInventoryFilteredItem(item, filterKey)

        if filteredItem
            and ItemMatchesTokens(filteredItem, tokens)
        then
            for index = 1, #categories do
                local key = categories[index].key

                if not hits[key]
                    and key ~= "currencies"
                    and MatchesCategory(filteredItem, key)
                then
                    hits[key] = true
                    remaining = remaining - 1
                end
            end
        end

        -- A guild's row is searched as its own list is: by what that guild
        -- lists.
        for index = 1, #guildCategories do
            local guildCategory = guildCategories[index]

            if not hits[guildCategory.key] then
                local listedItem =
                    BuildGuildListedItem(item, guildCategory)

                if listedItem
                    and ItemMatchesTokens(listedItem, tokens)
                then
                    hits[guildCategory.key] = true
                    remaining = remaining - 1
                end
            end
        end

        if remaining <= 0 then
            break
        end
    end

    return hits
end

function BCO:RefreshSearchResults(
    callbackText
)
    if not self.active
        or not BCO.screen
    then
        return
    end

    local previousText = self.searchText or ""

    self.searchText =
        self:ReadSearchText(callbackText)

    -- ESO fires search-result updates for every inventory change even when
    -- the search box is empty. Nothing about the search changed, so leave
    -- the BCO list alone; snapshot changes reach it through the index.
    if self.searchText == previousText then
        return
    end

    Count("search refreshes")

    local current =
        BCO.screen:GetCurrentList()

    if current == self.itemList then
        self:RefreshItemList(true)

        local selectedData =
            self.itemList:GetTargetData()

        self.lastSelectedItemData = selectedData

        self:ScheduleItemTooltip(
            selectedData
        )
    elseif current == self.categoryList then
        self:RefreshCategoryList(true)
    end
end

function BCO:ScheduleSearchRefresh(
    callbackText
)
    Count("search callbacks")
    self.searchRefreshGeneration =
        self.searchRefreshGeneration + 1

    local generation =
        self.searchRefreshGeneration

    zo_callLater(function()
        if generation
                ~= BCO.searchRefreshGeneration
            or not BCO.active
        then
            return
        end

        BCO:RefreshSearchResults(
            callbackText
        )
    end, 0)
end

-- Collects the items for one category under the current source filter and
-- search text. The result is left unsorted; BuildSectionedItemRows sorts
-- rows by section and name in a single pass.
function BCO:FilterItems(categoryKey)
    local result = {}
    local tokens = SearchTokens(self.searchText or "")
    local filterKey =
        self:GetInventoryFilterKey()

    -- A guild's category is its listings, whatever the source filter.
    if IsGuildCategoryKey(categoryKey) then
        local guildCategory =
            self:FindGuildCategory(categoryKey)

        for _, item in pairs(
            guildCategory and self.aggregatedItems or {}
        ) do
            local listedItem =
                BuildGuildListedItem(item, guildCategory)

            if listedItem
                and ItemMatchesTokens(listedItem, tokens)
            then
                result[#result + 1] = listedItem
            end
        end

        self.filteredItems = result
        return result
    end

    for _, item in pairs(self.aggregatedItems) do
        local filteredItem =
            BuildInventoryFilteredItem(
                item,
                filterKey
            )

        if filteredItem
            and MatchesCategory(
                filteredItem,
                categoryKey
            )
            and ItemMatchesTokens(
                filteredItem,
                tokens
            )
        then
            result[#result + 1] = filteredItem
        end
    end

    self.filteredItems = result
    return result
end

local function MenuEquality(left, right)
    return left == right
        or (
            left
            and right
            and left.bcoKey == right.bcoKey
        )
end

local function SetupCategoryList(list)
    list:AddDataTemplate(
        "ZO_GamepadItemEntryTemplate",
        ZO_SharedGamepadEntry_OnSetup,
        ZO_GamepadMenuEntryTemplateParametricListFunction,
        MenuEquality
    )

    list:AddDataTemplateWithHeader(
        "ZO_GamepadItemEntryTemplate",
        ZO_SharedGamepadEntry_OnSetup,
        ZO_GamepadMenuEntryTemplateParametricListFunction,
        MenuEquality,
        "ZO_GamepadMenuEntryHeaderTemplate"
    )

    if list.SetReselectBehavior
        and ZO_PARAMETRIC_SCROLL_LIST_RESELECT_BEHAVIOR
    then
        list:SetReselectBehavior(
            ZO_PARAMETRIC_SCROLL_LIST_RESELECT_BEHAVIOR
                .MATCH_OR_RESET_TO_DEFAULT
        )
    end
end

local function SetupItemList(list)
    list:AddDataTemplate(
        "ZO_GamepadItemSubEntryTemplate",
        ZO_SharedGamepadEntry_OnSetup,
        ZO_GamepadMenuEntryTemplateParametricListFunction,
        MenuEquality
    )

    list:AddDataTemplateWithHeader(
        "ZO_GamepadItemSubEntryTemplate",
        ZO_SharedGamepadEntry_OnSetup,
        ZO_GamepadMenuEntryTemplateParametricListFunction,
        MenuEquality,
        "ZO_GamepadMenuEntryHeaderTemplate"
    )
end

local function FormatSectionHeader(sectionName)
    if not sectionName or sectionName == "" then
        sectionName = "Items"
    end

    if zo_strformat and SI_INVENTORY_HEADER then
        return zo_strformat(
            SI_INVENTORY_HEADER,
            sectionName
        )
    end

    return sectionName
end

local function GetEnumString(enumName, enumValue)
    if type(GetString) ~= "function"
        or enumValue == nil
    then
        return nil
    end

    local ok, value = pcall(
        GetString,
        enumName,
        enumValue
    )

    if ok
        and type(value) == "string"
        and value ~= ""
    then
        return value
    end

    return nil
end

local function GetItemLinkWeaponTypeSafe(itemLink)
    if type(GetItemLinkWeaponType) ~= "function"
        or not itemLink
        or itemLink == ""
    then
        return nil
    end

    local ok, weaponType = pcall(
        GetItemLinkWeaponType,
        itemLink
    )

    if ok then
        return weaponType
    end

    return nil
end

-- Mirrors ESO's current gamepad weapon grouping. This deliberately groups
-- individual flame/frost/lightning staves under Destruction Staff and the
-- one-handed weapon types under One-Handed Melee.
local function GetWeaponSectionName(item)
    local weaponType =
        GetItemLinkWeaponTypeSafe(
            item.itemLink
        )

    if not weaponType
        or weaponType == WEAPONTYPE_NONE
    then
        return nil
    end

    local categoryType = nil

    if weaponType == WEAPONTYPE_AXE
        or weaponType == WEAPONTYPE_HAMMER
        or weaponType == WEAPONTYPE_SWORD
        or weaponType == WEAPONTYPE_DAGGER
    then
        categoryType =
            GAMEPAD_WEAPON_CATEGORY_ONE_HANDED_MELEE
    elseif weaponType == WEAPONTYPE_TWO_HANDED_SWORD
        or weaponType == WEAPONTYPE_TWO_HANDED_AXE
        or weaponType == WEAPONTYPE_TWO_HANDED_HAMMER
    then
        categoryType =
            GAMEPAD_WEAPON_CATEGORY_TWO_HANDED_MELEE
    elseif weaponType == WEAPONTYPE_FIRE_STAFF
        or weaponType == WEAPONTYPE_FROST_STAFF
        or weaponType == WEAPONTYPE_LIGHTNING_STAFF
    then
        categoryType =
            GAMEPAD_WEAPON_CATEGORY_DESTRUCTION_STAFF
    elseif weaponType == WEAPONTYPE_HEALING_STAFF then
        categoryType =
            GAMEPAD_WEAPON_CATEGORY_RESTORATION_STAFF
    elseif weaponType == WEAPONTYPE_BOW then
        categoryType =
            GAMEPAD_WEAPON_CATEGORY_TWO_HANDED_BOW
    else
        categoryType =
            GAMEPAD_WEAPON_CATEGORY_UNCATEGORIZED
    end

    if categoryType
        and categoryType
            ~= GAMEPAD_WEAPON_CATEGORY_UNCATEGORIZED
    then
        local categoryName = GetEnumString(
            "SI_GAMEPADWEAPONCATEGORY",
            categoryType
        )

        if categoryName then
            return FormatSectionHeader(
                categoryName
            )
        end
    end

    local weaponName = GetEnumString(
        "SI_WEAPONTYPE",
        weaponType
    )

    return weaponName
        and FormatSectionHeader(weaponName)
        or nil
end

local APPAREL_SECTION_ORDER = {}

local function RegisterApparelOrder(equipType, order)
    if equipType ~= nil then
        APPAREL_SECTION_ORDER[equipType] = order
    end
end

RegisterApparelOrder(EQUIP_TYPE_HEAD, 10)
RegisterApparelOrder(EQUIP_TYPE_SHOULDERS, 20)
RegisterApparelOrder(EQUIP_TYPE_CHEST, 30)
RegisterApparelOrder(EQUIP_TYPE_HAND, 40)
RegisterApparelOrder(EQUIP_TYPE_WAIST, 50)
RegisterApparelOrder(EQUIP_TYPE_LEGS, 60)
RegisterApparelOrder(EQUIP_TYPE_FEET, 70)
RegisterApparelOrder(EQUIP_TYPE_NECK, 80)
RegisterApparelOrder(EQUIP_TYPE_RING, 90)
RegisterApparelOrder(EQUIP_TYPE_COSTUME, 100)

-- ESO's normal Inventory presents worn equipment primarily through equipment
-- slots rather than one combined Apparel page. All Inventories therefore uses
-- those slot names as its own useful Apparel subsections.
local function GetApparelSectionName(item)
    local equipType = item.equipType

    if not equipType
        or equipType == EQUIP_TYPE_INVALID
    then
        return nil, nil
    end

    local sectionName = GetEnumString(
        "SI_EQUIPTYPE",
        equipType
    )

    if sectionName then
        return FormatSectionHeader(sectionName),
            APPAREL_SECTION_ORDER[equipType]
            or 999
    end

    return nil, nil
end

-- Reusable scratch table for ZO_InventoryUtils_Gamepad_GetBestItemCategoryDescription,
-- which only reads the fields below. Section names are cached per item
-- (see GetItemSectionInfo), so this runs once per unique item per index.
local nativeSectionItemData = {}

local function GetNativeUtilitySectionName(item)
    if type(
        ZO_InventoryUtils_Gamepad_GetBestItemCategoryDescription
    ) ~= "function"
    then
        return nil
    end

    local itemData = nativeSectionItemData
    itemData.itemLink = item.itemLink or ""
    itemData.name = item.name or ""
    itemData.rawName = item.name or ""
    itemData.iconFile = item.icon or ""
    itemData.stackCount = item.totalCount or 1
    itemData.itemType = item.itemType or 0
    itemData.specializedItemType =
        item.specializedItemType or 0
    itemData.equipType =
        item.equipType or EQUIP_TYPE_INVALID
    itemData.displayQuality =
        item.quality or ITEM_DISPLAY_QUALITY_NORMAL
    itemData.quality =
        item.quality or ITEM_DISPLAY_QUALITY_NORMAL

    local ok, sectionName = pcall(
        ZO_InventoryUtils_Gamepad_GetBestItemCategoryDescription,
        itemData
    )

    if ok
        and type(sectionName) == "string"
        and sectionName ~= ""
    then
        return FormatSectionHeader(
            sectionName
        )
    end

    return nil
end

local function GetFallbackSectionName(item)
    local specializedName = GetEnumString(
        "SI_SPECIALIZEDITEMTYPE",
        item.specializedItemType or 0
    )

    if specializedName then
        return FormatSectionHeader(
            specializedName
        )
    end

    local itemTypeName = GetEnumString(
        "SI_ITEMTYPE",
        item.itemType or 0
    )

    if itemTypeName then
        return FormatSectionHeader(
            itemTypeName
        )
    end

    return FormatSectionHeader("Items")
end

-- ESO's native inventory groups furnishings by furniture category (Lighting,
-- Seating, Structures, ...). BCO items come from snapshots without live bag
-- slots, so the category is resolved from the item link instead. The result
-- is cached on the aggregated item because section names are recomputed on
-- every list refresh.
local function GetFurnishingSectionName(item)
    if item.bcoFurnishingSection ~= nil then
        return item.bcoFurnishingSection or nil
    end

    item.bcoFurnishingSection = false

    if not IsFurnishing(item)
        or type(GetItemLinkFurnitureDataId)
            ~= "function"
        or type(GetFurnitureCategoryInfo)
            ~= "function"
    then
        return nil
    end

    local itemLink = item.itemLink

    if not itemLink or itemLink == "" then
        return nil
    end

    local ok, furnitureDataId = pcall(
        GetItemLinkFurnitureDataId,
        itemLink
    )

    if not ok
        or not furnitureDataId
        or furnitureDataId == 0
    then
        return nil
    end

    -- Both calls return categoryId, subcategoryId as their first two values.
    local categoryId, subcategoryId = nil, nil
    local infoFunction = type(GetFurnitureDataCategoryInfo) == "function"
        and GetFurnitureDataCategoryInfo
        or GetFurnitureDataInfo

    if type(infoFunction) == "function" then
        local okCategory, id, subId = pcall(
            infoFunction,
            furnitureDataId
        )

        if okCategory then
            categoryId, subcategoryId = id, subId
        end
    end

    local function CategoryName(id)
        if not id or id == 0 then
            return nil
        end

        local okName, name = pcall(GetFurnitureCategoryInfo, id)

        if okName and type(name) == "string" and name ~= "" then
            return name
        end

        return nil
    end

    local categoryName = CategoryName(categoryId)
    local subcategoryName = nil
    local settings = BCO.savedVars and BCO.savedVars.settings

    if not settings or settings.furnishingSubcategories ~= false then
        subcategoryName = CategoryName(subcategoryId)
    end

    -- Same header shape as the Furnishing Vault (Vault Categories addon):
    -- "Lighting - Candles"; category-only when the two coincide or one is missing.
    local sectionName = nil

    if categoryName and subcategoryName
        and subcategoryName ~= categoryName
    then
        sectionName = categoryName .. " - " .. subcategoryName
    else
        sectionName = categoryName or subcategoryName
    end

    if sectionName then
        item.bcoFurnishingSection =
            FormatSectionHeader(sectionName)

        return item.bcoFurnishingSection
    end

    return nil
end

-- Drop the cached furnishing section (and the dependent section caches) on
-- every aggregate item so a header-shape change shows on the next refresh.
function BCO:InvalidateFurnishingSections()
    local aggregate = self.aggregatedItems

    if type(aggregate) ~= "table" then
        return
    end

    for _, item in pairs(aggregate) do
        if type(item) == "table" and rawget(item, "bcoFurnishingSection") ~= nil then
            item.bcoFurnishingSection = nil
            item.bcoSection = nil
            item.bcoSectionApparel = nil
        end
    end
end

local function ComputeItemSectionInfo(item, categoryKey)
    local weaponSection =
        GetWeaponSectionName(item)

    if weaponSection then
        return weaponSection, 100
    end

    local furnishingSection =
        GetFurnishingSectionName(item)

    if furnishingSection then
        return furnishingSection, 300
    end

    if categoryKey == "apparel"
        or categoryKey == "companion"
        or item.itemType == ITEMTYPE_ARMOR
    then
        local apparelSection, apparelOrder =
            GetApparelSectionName(item)

        if apparelSection then
            return apparelSection,
                apparelOrder or 200
        end
    end

    local nativeSection =
        GetNativeUtilitySectionName(item)

    if nativeSection then
        return nativeSection, 300
    end

    return GetFallbackSectionName(item), 900
end

-- Section lookups cost several GetString/zo_strformat and item-link calls
-- per item. Cache them on the aggregate item (views read through to it via
-- rawget on the underlying table) keyed by whether the apparel-slot rule
-- applied, which is the only category-dependent branch above.
local function GetItemSectionInfo(item, categoryKey)
    local apparelRule = categoryKey == "apparel"
        or categoryKey == "companion"
    local cacheKey = apparelRule
        and "bcoSectionApparel"
        or "bcoSection"
    local cached = item[cacheKey]

    if cached then
        return cached.name, cached.order, cached.normalized
    end

    local name, order =
        ComputeItemSectionInfo(item, categoryKey)

    cached = {
        name = name,
        order = order or 999,
        normalized = Lower(name),
    }

    -- Store on the aggregate item rather than a filtered view so every
    -- source filter shares one cache entry.
    local target = item
    local meta = getmetatable(item)

    if meta and meta.__index and type(meta.__index) == "table" then
        target = meta.__index
    end

    target[cacheKey] = cached

    return cached.name, cached.order, cached.normalized
end

local function BuildSectionedItemRows(items, categoryKey)
    local rows = {}

    for index = 1, #items do
        local item = items[index]
        local sectionName, sectionOrder, normalizedSection =
            GetItemSectionInfo(
                item,
                categoryKey
            )

        rows[#rows + 1] = {
            item = item,
            sectionName = sectionName,
            sectionOrder = sectionOrder or 999,
            normalizedSection = normalizedSection,
        }
    end

    table.sort(rows, function(left, right)
        -- Apparel has a natural equipment-slot order. All other sections keep
        -- ESO's familiar alphabetic category ordering.
        if categoryKey == "apparel"
            or categoryKey == "companion"
        then
            if left.sectionOrder
                ~= right.sectionOrder
            then
                return left.sectionOrder
                    < right.sectionOrder
            end
        elseif left.normalizedSection
            ~= right.normalizedSection
        then
            return left.normalizedSection
                < right.normalizedSection
        end

        if left.normalizedSection
            == right.normalizedSection
        then
            if left.item.normalizedName
                == right.item.normalizedName
            then
                return tostring(left.item.key)
                    < tostring(right.item.key)
            end

            return left.item.normalizedName
                < right.item.normalizedName
        end

        return left.normalizedSection
            < right.normalizedSection
    end)

    return rows
end

local function ColorizeLocationRow(text)
    if ZO_SELECTED_TEXT
        and type(ZO_SELECTED_TEXT.Colorize) == "function"
    then
        return ZO_SELECTED_TEXT:Colorize(text)
    end

    return text
end

local function BuildSortedLocationRows(item)
    local rows = {}
    local currentName = Lower(CharacterName())
    local currentEquippedName = currentName .. " (equipped)"

    for name, count in pairs(item.locations or {}) do
        local lowered = Lower(name)

        rows[#rows + 1] = {
            name = name,
            sortName = lowered,
            count = count or 0,
            isBank = lowered == "bank",
            isCurrent = lowered == currentName
                or lowered == currentEquippedName,
        }
    end

    table.sort(rows, function(left, right)
        if left.isBank ~= right.isBank then
            return left.isBank
        end

        if left.isCurrent ~= right.isCurrent then
            return left.isCurrent
        end

        if left.count ~= right.count then
            return left.count > right.count
        end

        return left.sortName < right.sortName
    end)

    return rows
end

local function FormatLocationLine(row)
    return ColorizeLocationRow(
        string.format(
            "%s  x%d",
            row.name,
            row.count
        )
    )
end

local function LocationStatusText(item)
    local rows = BuildSortedLocationRows(item)

    if #rows == 0 then
        return ""
    end

    -- Keep a fixed three-row body under ITEM LOCATIONS. Two exact locations
    -- are shown, followed by a summary row when more locations exist. This
    -- keeps the tooltip anchored without reserving an unnecessary fourth
    -- row that would place the item details too high on the screen.
    local lines = { "ITEM LOCATIONS" }
    local visibleCount = math.min(
        #rows,
        BCO.collapsedLocationRows
    )

    for index = 1, visibleCount do
        lines[#lines + 1] =
            FormatLocationLine(rows[index])
    end

    if #rows > visibleCount then
        local hiddenCount = #rows - visibleCount
        local hiddenTotal = 0

        for index = visibleCount + 1, #rows do
            hiddenTotal = hiddenTotal
                + rows[index].count
        end

        local locationWord = hiddenCount == 1
            and "OTHER LOCATION"
            or "OTHER LOCATIONS"

        lines[#lines + 1] = ColorizeLocationRow(
            string.format(
                "%d %s  x%d",
                hiddenCount,
                locationWord,
                hiddenTotal
            )
        )
    end

    while #lines < 1 + BCO.collapsedLocationBodyRows do
        lines[#lines + 1] = " "
    end

    return table.concat(lines, "\n")
end

local function ExpandedLocationText(item)
    local rows = BuildSortedLocationRows(item)
    local lines = {}

    for index = 1, #rows do
        lines[#lines + 1] =
            FormatLocationLine(rows[index])
    end

    return table.concat(lines, "\n"), #rows
end

local function LocationCount(item)
    local count = 0

    for _ in pairs(item and item.locations or {}) do
        count = count + 1
    end

    return count
end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.BuildSectionedItemRows = BuildSectionedItemRows
I.ExpandedLocationText = ExpandedLocationText
I.IsGuildCategoryKey = IsGuildCategoryKey
I.LocationCount = LocationCount
I.LocationStatusText = LocationStatusText
I.SetupCategoryList = SetupCategoryList
I.SetupItemList = SetupItemList
