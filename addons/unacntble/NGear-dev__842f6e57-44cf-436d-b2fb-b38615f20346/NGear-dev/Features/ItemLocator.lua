NGear = NGear or {}
NGear.Features = NGear.Features or {}

local ItemLocator = {}
NGear.ItemLocator = ItemLocator
NGear.Features.ItemLocator = ItemLocator

local Codec = NGear.ItemLocatorCodec
local C = {
    VERSION = 2,
    NAMESPACE = "ItemLocator",
    EVENT_NAMESPACE = "NGear_ItemLocator",
    FLUSH_UPDATE = "NGear_ItemLocator_Flush",
    FULL_SCAN_UPDATE = "NGear_ItemLocator_FullScan",
    BANK_SCAN_UPDATE = "NGear_ItemLocator_BankScan",
    CHARACTER_SCAN_UPDATE = "NGear_ItemLocator_CharacterScan",
    STORAGE_SCAN_UPDATE = "NGear_ItemLocator_StorageScan",
    COMPACTION_UPDATE = "NGear_ItemLocator_Compaction",
    BROWSER_BUILD_UPDATE = "NGear_ItemLocator_BrowserBuild",
    CATEGORY_BUILD_UPDATE = "NGear_ItemLocator_CategoryBuild",
    FLUSH_DELAY_MS = 250,
    RESCAN_DELAY_MS = 100,
    SCAN_BUDGET_MS = 2,
    SCAN_MAX_SLOTS_PER_FRAME = 8,
    BROWSER_BUILD_BUDGET_MS = 2,
    BROWSER_BUILD_MAX_ITEMS_PER_FRAME = 64,
    CATEGORY_BUILD_MAX_ITEMS_PER_FRAME = 64,
    COMPACTION_MAX_STEPS_PER_FRAME = 128,
    -- PS5 can corrupt the add-on save with strings well below ESO's nominal limit.
    PAYLOAD_CHUNK_LENGTH = 240,
    DISPLAY_SCALE_MIN = 50,
    DISPLAY_SCALE_MAX = 150,
    DISPLAY_OPACITY_MIN = 0,
    DISPLAY_OPACITY_MAX = 100,
    SORT_ALPHABETICAL = 1,
    SORT_QUALITY = 2,
}

local DISPLAY_DEFAULTS = {
    x = 50,
    y = 50,
    f = NGear.Util.GetDefaultFont(),
    s = 100,
    o = 94,
    r = C.SORT_ALPHABETICAL,
}

local defaults = {
    v = C.VERSION,
    e = false,
    c = {},
    p = {},
    k = { t = 0, p = {} },
    m = { t = 0, p = {} },
    f = { t = 0, p = {} },
    h = {},
    x = {},
    u = DISPLAY_DEFAULTS,
}
NGear.Settings.RegisterAccountWideDefaults(C.NAMESPACE, defaults)

local savedVariables
local initialized = false
local playerActive = false
local eventsRegistered = false
local bankOpen = false
local furnitureVaultOpen = false
local houseBankBag
local bankCacheReady = false
local furnitureVaultCacheReady = false
local houseBankCacheReady = false
local characterCacheReady = false
local catalogLookupReady = false
local catalogLookupNextId = 1
local catalogCompactionNeeded = false
local catalogCompaction
local browserOpen = false
local browserChanges
local unavailableData = false
-- The identity itself is the lookup key. This keeps lookups exact while avoiding
-- the former second unpack/API/identity pass required to verify every hash hit.
local catalogIdentityToId = {}
local dirty = { b = false, w = false, k = false, m = false, f = false, h = false }
local aggregates = { b = {}, w = {}, k = {}, m = {}, f = {}, h = {} }
local slotIds = {}
local slotCounts = {}
local codecBuffer = {}
local codecIds = {}
local codecFields = {}
local decodeScratch = {}
local identityParts = {}
local categoryItemData = {}
local ScheduleCompaction
local CancelCompaction
local CancelCharacterScan
local CancelStorageScan
local StartCharacterScan
local StartStorageScan
local characterScanJob
local storageScanJob
local browserBuildJob
local categoryBuildJob

local TRACKED_BAGS = {}
local BANK_BAGS = {}

local function Clear(values)
    for key in pairs(values) do values[key] = nil end
end

local function IsTrue(value)
    return value == true and 1 or 0
end

local function Number(value)
    return tonumber(value) or 0
end

local function IsPayload(value)
    if type(value) ~= "table" then return false end
    local length = #value
    for key, chunk in pairs(value) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 or key > length
            or type(chunk) ~= "string" or #chunk > C.PAYLOAD_CHUNK_LENGTH then
            return false
        end
    end
    return true
end

local function SafeNumber(api, ...)
    if type(api) ~= "function" then return 0 end
    return Number(api(...))
end

local function SafeBoolean(api, ...)
    if type(api) ~= "function" then return 0 end
    return IsTrue(api(...))
end

local function GetCharacterName(name)
    name = tostring(name or "")
    if zo_strformat and SI_UNIT_NAME then
        name = zo_strformat(SI_UNIT_NAME, name)
    end
    return name
end

local function GetCurrentCharacterKey()
    if GetCurrentCharacterId then
        local characterId = GetCurrentCharacterId()
        if characterId ~= nil and tostring(characterId) ~= "" then
            return tostring(characterId)
        end
    end
    return GetCharacterName(GetUnitName and GetUnitName("player") or "")
end

local function GetCurrentCharacterName()
    return GetCharacterName(GetUnitName and GetUnitName("player") or "")
end

local function GetBankName()
    if GetString and SI_GAMEPAD_INVENTORY_STACK_COUNT_BAG_BANK then
        local name = GetString(SI_GAMEPAD_INVENTORY_STACK_COUNT_BAG_BANK)
        if name and name ~= "" then return name end
    end
    return NGear.L("item_locator.bank")
end

local function GetCraftBagName()
    if GetString and SI_GAMEPAD_INVENTORY_CRAFT_BAG_HEADER then
        local name = GetString(SI_GAMEPAD_INVENTORY_CRAFT_BAG_HEADER)
        if name and name ~= "" then return name end
    end
    return NGear.L("item_locator.craft_bag")
end

local function GetFurnitureVaultName()
    if GetString and SI_GAMEPAD_INVENTORY_STACK_COUNT_BAG_FURNITURE_VAULT then
        local name = GetString(SI_GAMEPAD_INVENTORY_STACK_COUNT_BAG_FURNITURE_VAULT)
        if name and name ~= "" then return name end
    end
    return NGear.L("item_locator.furniture_vault")
end

local function GetHouseStorageName(bagId)
    local collectibleId = GetCollectibleForBag and Number(GetCollectibleForBag(bagId)) or 0
    local name = ""
    if collectibleId > 0 then
        name = GetCollectibleNickname and tostring(GetCollectibleNickname(collectibleId) or "") or ""
        if name == "" and GetCollectibleName then name = tostring(GetCollectibleName(collectibleId) or "") end
    end
    if name == "" and GetString then name = tostring(GetString("SI_BAG", bagId) or "") end
    return name ~= "" and name or NGear.L("item_locator.house_storage")
end

local function RequestPrioritySave()
    if not GetAddOnManager then return end
    local manager = GetAddOnManager()
    if manager and manager.RequestAddOnSavedVariablesPrioritySave then
        manager:RequestAddOnSavedVariablesPrioritySave(NGear.name or "NGear")
    end
end

local function GetDisplaySettings()
    if not savedVariables then return DISPLAY_DEFAULTS end
    if type(savedVariables.u) ~= "table" then savedVariables.u = {} end
    local settings = savedVariables.u
    settings.x = NGear.Util.Clamp(tonumber(settings.x) or DISPLAY_DEFAULTS.x, 0, 100)
    settings.y = NGear.Util.Clamp(tonumber(settings.y) or DISPLAY_DEFAULTS.y, 0, 100)
    settings.s = NGear.Util.Clamp(NGear.Util.Round(tonumber(settings.s) or DISPLAY_DEFAULTS.s), C.DISPLAY_SCALE_MIN, C.DISPLAY_SCALE_MAX)
    settings.o = NGear.Util.Clamp(NGear.Util.Round(tonumber(settings.o) or DISPLAY_DEFAULTS.o), C.DISPLAY_OPACITY_MIN, C.DISPLAY_OPACITY_MAX)
    settings.r = Number(settings.r) == C.SORT_QUALITY and C.SORT_QUALITY or C.SORT_ALPHABETICAL
    if not NGear.Util.IsFontChoice(settings.f) then settings.f = DISPLAY_DEFAULTS.f end
    return settings
end

local function RefreshDisplay()
    if type(ItemLocator.RefreshDisplay) == "function" then ItemLocator.RefreshDisplay() end
end

local function EnsureSchema()
    if savedVariables.v ~= C.VERSION then
        savedVariables.v = C.VERSION
        savedVariables.e = false
        savedVariables.c = {}
        savedVariables.p = {}
        savedVariables.k = { t = 0, p = {} }
        savedVariables.m = { t = 0, p = {} }
        savedVariables.f = { t = 0, p = {} }
        savedVariables.h = {}
        savedVariables.x = {}
        savedVariables.u = {}
        GetDisplaySettings()
        return
    end
    savedVariables.e = savedVariables.e == true
    if type(savedVariables.c) ~= "table" then savedVariables.c = {} end
    if type(savedVariables.p) ~= "table" then savedVariables.p = {} end
    for characterKey, record in pairs(savedVariables.p) do
        if type(record) ~= "table" then
            savedVariables.p[characterKey] = nil
        else
            record.n = tostring(record.n or "")
            record.t = Number(record.t)
            if not IsPayload(record.b) then record.b = {} end
            if not IsPayload(record.w) then record.w = {} end
        end
    end
    if type(savedVariables.k) ~= "table" then savedVariables.k = { t = 0, p = {} } end
    savedVariables.k.t = Number(savedVariables.k.t)
    if not IsPayload(savedVariables.k.p) then savedVariables.k.p = {} end
    if type(savedVariables.m) ~= "table" then savedVariables.m = { t = 0, p = {} } end
    savedVariables.m.t = Number(savedVariables.m.t)
    if not IsPayload(savedVariables.m.p) then savedVariables.m.p = {} end
    if type(savedVariables.f) ~= "table" then savedVariables.f = { t = 0, p = {} } end
    savedVariables.f.t = Number(savedVariables.f.t)
    if not IsPayload(savedVariables.f.p) then savedVariables.f.p = {} end
    if type(savedVariables.h) ~= "table" then savedVariables.h = {} end
    for bagId, record in pairs(savedVariables.h) do
        if type(record) ~= "table" then
            savedVariables.h[bagId] = nil
        else
            record.t = Number(record.t)
            if not IsPayload(record.p) then record.p = {} end
        end
    end
    if type(savedVariables.x) ~= "table" then savedVariables.x = {} end
    GetDisplaySettings()
end

local function BuildBagLists()
    Clear(TRACKED_BAGS)
    Clear(BANK_BAGS)
    if BAG_BACKPACK ~= nil then TRACKED_BAGS[BAG_BACKPACK] = "b" end
    if BAG_WORN ~= nil then TRACKED_BAGS[BAG_WORN] = "w" end
    if BAG_VIRTUAL ~= nil then TRACKED_BAGS[BAG_VIRTUAL] = "m" end
    if BAG_BANK ~= nil then
        TRACKED_BAGS[BAG_BANK] = "k"
        BANK_BAGS[#BANK_BAGS + 1] = BAG_BANK
    end
    if BAG_SUBSCRIBER_BANK ~= nil then
        TRACKED_BAGS[BAG_SUBSCRIBER_BANK] = "k"
        BANK_BAGS[#BANK_BAGS + 1] = BAG_SUBSCRIBER_BANK
    end
    if BAG_FURNITURE_VAULT ~= nil then TRACKED_BAGS[BAG_FURNITURE_VAULT] = "f" end
    if BAG_HOUSE_BANK_ONE ~= nil and BAG_HOUSE_BANK_TEN ~= nil then
        for bagId = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do TRACKED_BAGS[bagId] = "h" end
    end
end

local function AddIdentityPart(value)
    identityParts[#identityParts + 1] = tostring(value or 0)
end

local function BuildVariantIdentity(itemLink, flags)
    Clear(identityParts)
    local itemType, specializedItemType = 0, 0
    if GetItemLinkItemType then itemType, specializedItemType = GetItemLinkItemType(itemLink) end
    local hasSet, setId = false, 0
    if GetItemLinkSetInfo then
        local setResult, _, _, _, _, resultSetId = GetItemLinkSetInfo(itemLink, false)
        hasSet, setId = setResult == true, Number(resultSetId)
    end
    local recipeListIndex, recipeIndex = 0, 0
    if GetItemLinkGrantedRecipeIndices then
        recipeListIndex, recipeIndex = GetItemLinkGrantedRecipeIndices(itemLink)
    end

    AddIdentityPart(SafeNumber(GetItemLinkItemId, itemLink))
    AddIdentityPart(itemType)
    AddIdentityPart(specializedItemType)
    AddIdentityPart(SafeNumber(GetItemLinkDisplayQuality, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkRequiredLevel, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkRequiredChampionPoints, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkTraitType, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkDefaultEnchantId, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkAppliedEnchantId, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkFinalEnchantId, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkItemStyle, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkOutfitStyleId, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkEquipType, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkArmorType, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkWeaponType, itemLink))
    AddIdentityPart(hasSet and setId or 0)
    AddIdentityPart(SafeNumber(GetItemLinkCombinationId, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkFurnitureDataId, itemLink))
    AddIdentityPart(recipeListIndex)
    AddIdentityPart(recipeIndex)
    AddIdentityPart(SafeBoolean(IsItemLinkCrafted, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkBindType, itemLink))
    AddIdentityPart(SafeBoolean(IsItemLinkBound, itemLink))
    AddIdentityPart(SafeBoolean(IsItemLinkStolen, itemLink))
    AddIdentityPart(SafeNumber(GetItemLinkActorCategory, itemLink))
    AddIdentityPart(flags)
    AddIdentityPart(GetItemLinkName and GetItemLinkName(itemLink) or "")
    if ITEMTYPE_MASTER_WRIT and itemType == ITEMTYPE_MASTER_WRIT and GenerateMasterWritBaseText then
        AddIdentityPart(GenerateMasterWritBaseText(itemLink))
    end
    return table.concat(identityParts, "\31")
end

local function GetSlotFlags(bagId, slotIndex, itemLink)
    local bindType = SafeNumber(GetItemBindType, bagId, slotIndex)
    local isBound = SafeBoolean(IsItemBound, bagId, slotIndex)
    local isStolen = SafeBoolean(IsItemLinkStolen, itemLink)
    return (bindType * 4) + isBound + (isStolen * 2)
end

local function FindCatalogId(identity)
    return catalogIdentityToId[identity]
end

local function AddCatalogLookup(identity, catalogId)
    if catalogIdentityToId[identity] == nil then catalogIdentityToId[identity] = catalogId end
end

local function GetOrCreateCatalogId(bagId, slotIndex, itemLink)
    local flags = GetSlotFlags(bagId, slotIndex, itemLink)
    local identity = BuildVariantIdentity(itemLink, flags)
    local catalogId = FindCatalogId(identity)
    if catalogId then return catalogId end

    local packed = Codec.PackVariant(itemLink, flags, codecBuffer, codecFields)
    if not packed then return nil end
    local catalog = savedVariables.c
    catalogId = #catalog + 1
    catalog[catalogId] = packed
    AddCatalogLookup(identity, catalogId)
    return catalogId
end

local function GetCharacterRecord()
    local characterKey = GetCurrentCharacterKey()
    local record = savedVariables.p[characterKey]
    if type(record) ~= "table" then
        record = { n = GetCurrentCharacterName(), t = 0, b = {}, w = {} }
        savedVariables.p[characterKey] = record
    end
    record.n = GetCurrentCharacterName()
    if not IsPayload(record.b) then record.b = {} end
    if not IsPayload(record.w) then record.w = {} end
    record.t = Number(record.t)
    return record
end

local function GetHouseBankRecord(bagId)
    local record = savedVariables.h[bagId]
    if type(record) ~= "table" then
        record = { t = 0, p = {} }
        savedVariables.h[bagId] = record
    end
    record.t = Number(record.t)
    if not IsPayload(record.p) then record.p = {} end
    return record
end

local function AdjustCount(location, catalogId, delta)
    if not catalogId or delta == 0 then return end
    local counts = aggregates[location]
    local nextCount = (counts[catalogId] or 0) + delta
    counts[catalogId] = nextCount > 0 and nextCount or nil
end

local function ClearBagCache(bagId)
    if slotIds[bagId] then Clear(slotIds[bagId]) end
    if slotCounts[bagId] then Clear(slotCounts[bagId]) end
end

local function ReadSlot(bagId, slotIndex)
    local itemLink = GetItemLink and GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT) or ""
    if itemLink == "" then return nil, 0 end
    local count = GetSlotStackSize and Number(GetSlotStackSize(bagId, slotIndex)) or 1
    if count <= 0 then return nil, 0 end
    local catalogId = GetOrCreateCatalogId(bagId, slotIndex, itemLink)
    return catalogId, catalogId and count or 0
end

local function EncodeLocation(location)
    return Codec.EncodeCountChunks(
        aggregates[location], C.PAYLOAD_CHUNK_LENGTH, codecBuffer, codecIds
    )
end

local function SaveLocation(record, key, location, bagId, checkRemovedIds)
    local payload = EncodeLocation(location)
    local previous = record[key]
    local changed = type(previous) ~= "table" or #previous ~= #payload
    if not changed then
        for index = 1, #payload do
            if previous[index] ~= payload[index] then changed = true break end
        end
    end
    if not changed then return end

    record[key] = payload
    local collectBrowserChanges = browserOpen and browserChanges ~= false
    if not checkRemovedIds and not collectBrowserChanges then return end

    local oldCounts = Codec.DecodeCounts(previous, decodeScratch)
    if not oldCounts then
        if browserOpen then browserChanges = false end
        return
    end
    local counts = aggregates[location]
    local changedCounts = collectBrowserChanges and {} or nil
    for id, oldCount in pairs(oldCounts) do
        local count = counts[id]
        if checkRemovedIds and not count then catalogCompactionNeeded = true end
        if changedCounts and oldCount ~= count then changedCounts[id] = count or 0 end
    end
    if changedCounts then
        for id, count in pairs(counts) do
            if not oldCounts[id] then changedCounts[id] = count end
        end
        if next(changedCounts) then
            browserChanges = browserChanges or {}
            browserChanges[#browserChanges + 1] = {
                source = record,
                kind = location == "h" and ("h" .. tostring(bagId)) or location,
                name = bagId and GetHouseStorageName(bagId) or GetCharacterName(record.n),
                counts = changedCounts,
            }
        end
    end
end

local function NotifyLocationChanges()
    local changes = browserChanges
    browserChanges = nil
    if changes ~= nil and ItemLocator.RefreshBrowser then ItemLocator.RefreshBrowser(changes) end
    ScheduleCompaction()
end

local function NotifyDataChanged()
    if ItemLocator.RefreshBrowser then ItemLocator.RefreshBrowser() end
end

local function FlushDirty()
    if not savedVariables then return end
    if dirty.b or dirty.w then
        local record = GetCharacterRecord()
        if dirty.b then SaveLocation(record, "b", "b") end
        if dirty.w then SaveLocation(record, "w", "w") end
    end
    if dirty.k then SaveLocation(savedVariables.k, "p", "k") end
    if dirty.m then SaveLocation(savedVariables.m, "p", "m") end
    if dirty.f then SaveLocation(savedVariables.f, "p", "f") end
    if dirty.h and houseBankBag then SaveLocation(GetHouseBankRecord(houseBankBag), "p", "h", houseBankBag) end
    dirty.b, dirty.w, dirty.k, dirty.m, dirty.f, dirty.h = false, false, false, false, false, false
    NotifyLocationChanges()
end

local function CancelUpdate(name)
    if EVENT_MANAGER and EVENT_MANAGER.UnregisterForUpdate then
        EVENT_MANAGER:UnregisterForUpdate(name)
    end
end

local function OnFlushUpdate()
    CancelUpdate(C.FLUSH_UPDATE)
    FlushDirty()
end

local function ScheduleFlush()
    if not EVENT_MANAGER or not EVENT_MANAGER.RegisterForUpdate then
        FlushDirty()
        return
    end
    CancelUpdate(C.FLUSH_UPDATE)
    EVENT_MANAGER:RegisterForUpdate(C.FLUSH_UPDATE, C.FLUSH_DELAY_MS, OnFlushUpdate)
end

local function GetScanTimeMilliseconds()
    if GetGameTimeMilliseconds then return Number(GetGameTimeMilliseconds()) end
    if GetFrameTimeMilliseconds then return Number(GetFrameTimeMilliseconds()) end
    return 0
end

local function PrepareCompaction()
    local startedAt = GetScanTimeMilliseconds()
    local processed = 0
    local function Checkpoint()
        processed = processed + 1
        if processed >= C.COMPACTION_MAX_STEPS_PER_FRAME
            or GetScanTimeMilliseconds() - startedAt >= C.SCAN_BUDGET_MS then
            coroutine.yield()
            startedAt, processed = GetScanTimeMilliseconds(), 0
        end
    end

    local locations = {}
    local function AddLocation(record, key)
        locations[#locations + 1] = { record = record, key = key, payload = record[key] }
    end
    for _, record in pairs(savedVariables.p) do
        AddLocation(record, "b")
        AddLocation(record, "w")
    end
    AddLocation(savedVariables.k, "p")
    AddLocation(savedVariables.m, "p")
    AddLocation(savedVariables.f, "p")
    for _, record in pairs(savedVariables.h) do AddLocation(record, "p") end

    local catalog = savedVariables.c
    local liveIds, counts, liveCount = {}, {}, 0
    for _, location in ipairs(locations) do
        if not Codec.DecodeCounts(location.payload, counts, Checkpoint) then return end
        for id in pairs(counts) do
            if type(catalog[id]) ~= "string" then return end
            if not liveIds[id] then
                liveCount = liveCount + 1
                liveIds[id] = true
            end
            Checkpoint()
        end
    end
    if liveCount == #catalog then return end

    local newCatalog, lookup, remap, fields = {}, {}, {}, {}
    for id = 1, #catalog do
        if liveIds[id] then
            local packed = catalog[id]
            local itemLink, flags = Codec.UnpackVariant(packed, fields)
            if not itemLink then return end
            local newId = #newCatalog + 1
            newCatalog[newId], remap[id] = packed, newId
            local identity = BuildVariantIdentity(itemLink, flags)
            if not lookup[identity] then lookup[identity] = newId end
        end
        Checkpoint()
    end

    local newCounts, buffer, ids = {}, {}, {}
    for _, location in ipairs(locations) do
        Codec.DecodeCounts(location.payload, counts, Checkpoint)
        Clear(newCounts)
        local changed = false
        for id, count in pairs(counts) do
            local newId = remap[id]
            newCounts[newId] = count
            if newId ~= id then changed = true end
            Checkpoint()
        end
        if changed then
            location.replacement = Codec.EncodeCountChunks(newCounts, C.PAYLOAD_CHUNK_LENGTH, buffer, ids, Checkpoint)
        end
    end

    local newAggregates, newSlotIds = {}, {}
    for location, oldCounts in pairs(aggregates) do
        local mapped = {}
        for id, count in pairs(oldCounts) do
            if remap[id] then mapped[remap[id]] = count end
            Checkpoint()
        end
        newAggregates[location] = mapped
    end
    for bagId, oldIds in pairs(slotIds) do
        local mapped = {}
        for slot, id in pairs(oldIds) do
            mapped[slot] = remap[id]
            Checkpoint()
        end
        newSlotIds[bagId] = mapped
    end

    -- Inventory changes cancel preparation. Commit only complete replacements in this tick.
    for _, location in ipairs(locations) do
        if location.replacement then location.record[location.key] = location.replacement end
    end
    savedVariables.c = newCatalog
    aggregates, slotIds, catalogIdentityToId = newAggregates, newSlotIds, lookup
end

CancelCompaction = function()
    if not catalogCompaction then return end
    CancelUpdate(C.COMPACTION_UPDATE)
    catalogCompaction = nil
end

local function OnCompactionUpdate()
    local ok, failure = coroutine.resume(catalogCompaction)
    if not ok or coroutine.status(catalogCompaction) == "dead" then
        CancelCompaction()
        catalogCompactionNeeded = false
        if not ok then error(failure) end
    end
end

ScheduleCompaction = function()
    if not catalogCompactionNeeded or catalogCompaction or not playerActive or not savedVariables.e
        or not catalogLookupReady or browserOpen or characterScanJob or storageScanJob
        or browserBuildJob or categoryBuildJob
        or dirty.b or dirty.w or dirty.k or dirty.m or dirty.f or dirty.h then return end
    catalogCompaction = coroutine.create(PrepareCompaction)
    EVENT_MANAGER:RegisterForUpdate(C.COMPACTION_UPDATE, 0, OnCompactionUpdate)
end

function ItemLocator.SetBrowserOpen(open)
    browserOpen = open
    if open then
        CancelCompaction()
    else
        ItemLocator.CancelBrowserSnapshotBuild()
        ScheduleCompaction()
    end
end

local function IsScanAccessible(job)
    if job.kind == "character" then
        return job.characterKey == GetCurrentCharacterKey()
    end
    if job.location == "k" then return bankOpen end
    if job.location == "f" then return furnitureVaultOpen end
    return houseBankBag == job.targetBag
end

local function TrackChangedSlot(job, bagId, slotIndex)
    local slots = job.changedSlots[bagId]
    if not slots then
        slots = {}
        job.changedSlots[bagId] = slots
    end
    slots[slotIndex] = true
end

local function BeginNextScanBag(job)
    job.bagIndex = job.bagIndex + 1
    local bagId = job.bags[job.bagIndex]
    if bagId == nil then
        job.currentBag = nil
        return false
    end
    job.currentBag = bagId
    job.slotRefs[bagId] = {}
    job.slotCounts[bagId] = {}
    job.lastSparseSlot = nil
    job.nextSlot = 0
    if BAG_VIRTUAL ~= nil and bagId == BAG_VIRTUAL and type(GetNextVirtualBagSlotId) == "function" then
        job.sparseApi = GetNextVirtualBagSlotId
    elseif BAG_FURNITURE_VAULT ~= nil and bagId == BAG_FURNITURE_VAULT
        and type(GetNextFurnitureVaultSlotId) == "function" then
        job.sparseApi = GetNextFurnitureVaultSlotId
    else
        job.sparseApi = nil
    end
    job.bagSize = job.sparseApi and 0 or (GetBagSize and Number(GetBagSize(bagId)) or 0)
    return true
end

local function GetNextScanSlot(job)
    if job.bagIndex > #job.bags then return nil end
    while job.currentBag or BeginNextScanBag(job) do
        local bagId = job.currentBag
        if job.sparseApi then
            local slotIndex = job.sparseApi(job.lastSparseSlot)
            if slotIndex ~= nil then
                job.lastSparseSlot = slotIndex
                return bagId, slotIndex
            end
        elseif job.nextSlot < job.bagSize then
            local slotIndex = job.nextSlot
            job.nextSlot = slotIndex + 1
            return bagId, slotIndex
        end
        job.currentBag = nil
    end
    return nil
end

local function ProcessScanSlot(job, bagId, slotIndex)
    local refs = job.slotRefs[bagId]
    local counts = job.slotCounts[bagId]
    local refCounts = job.refCounts[job.bagLocations[bagId]]
    local oldRef = refs[slotIndex]
    if oldRef then
        local remaining = refCounts[oldRef] - counts[slotIndex]
        refCounts[oldRef] = remaining > 0 and remaining or nil
        refs[slotIndex], counts[slotIndex] = nil, nil
    end
    local itemLink = GetItemLink and GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT) or ""
    if itemLink == "" then return end
    local count = GetSlotStackSize and Number(GetSlotStackSize(bagId, slotIndex)) or 1
    if count <= 0 then return end
    local flags = GetSlotFlags(bagId, slotIndex, itemLink)
    local identity = BuildVariantIdentity(itemLink, flags)
    local ref = job.identityToRef[identity]
    if not ref then
        ref = #job.identities + 1
        job.identities[ref] = identity
        job.identityToRef[identity] = ref
        job.catalogIds[ref] = FindCatalogId(identity)
        if not job.catalogIds[ref] then
            job.packed[ref] = Codec.PackVariant(itemLink, flags, codecBuffer, codecFields)
        end
        if not job.catalogIds[ref] and not job.packed[ref] then
            job.identities[ref] = nil
            job.identityToRef[identity] = nil
            return
        end
    end
    refCounts[ref] = (refCounts[ref] or 0) + count
    refs[slotIndex], counts[slotIndex] = ref, count
end

local function CommitScanRuntime(job)
    local refToCatalogId = {}
    for index = 1, #job.locations do
        local location = job.locations[index]
        Clear(aggregates[location])
        for ref, count in pairs(job.refCounts[location]) do
            local catalogId = refToCatalogId[ref] or job.catalogIds[ref] or FindCatalogId(job.identities[ref])
            if not catalogId then
                catalogId = #savedVariables.c + 1
                savedVariables.c[catalogId] = job.packed[ref]
                AddCatalogLookup(job.identities[ref], catalogId)
            end
            refToCatalogId[ref] = catalogId
            aggregates[location][catalogId] = count
        end
    end
    for index = 1, #job.bags do
        local bagId = job.bags[index]
        local refs = job.slotRefs[bagId]
        for slotIndex, ref in pairs(refs) do refs[slotIndex] = refToCatalogId[ref] end
        ClearBagCache(bagId)
        slotIds[bagId] = refs
        slotCounts[bagId] = job.slotCounts[bagId]
    end
end

local function CommitCharacterScan(job)
    CommitScanRuntime(job)

    local timestamp = GetTimeStamp and Number(GetTimeStamp()) or 0
    local record = GetCharacterRecord()
    record.t = timestamp
    SaveLocation(record, "b", "b", nil, true)
    SaveLocation(record, "w", "w", nil, true)
    dirty.b, dirty.w = false, false
    if job.refCounts.m then
        savedVariables.m.t = timestamp
        SaveLocation(savedVariables.m, "p", "m", nil, true)
        dirty.m = false
    end
    characterCacheReady = true
    RequestPrioritySave()
    NotifyLocationChanges()
end

local function CommitStorageScan(job)
    CommitScanRuntime(job)

    local timestamp = GetTimeStamp and Number(GetTimeStamp()) or 0
    local location = job.location
    if location == "k" then
        savedVariables.k.t = timestamp
        SaveLocation(savedVariables.k, "p", "k", nil, true)
        dirty.k = false
        bankCacheReady = bankOpen
    elseif location == "f" then
        savedVariables.f.t = timestamp
        SaveLocation(savedVariables.f, "p", "f", nil, true)
        dirty.f = false
        furnitureVaultCacheReady = furnitureVaultOpen
    else
        local record = GetHouseBankRecord(job.targetBag)
        record.t = timestamp
        SaveLocation(record, "p", "h", job.targetBag, true)
        dirty.h = false
        houseBankCacheReady = houseBankBag == job.targetBag
    end
    RequestPrioritySave()
    NotifyLocationChanges()
end

local function CreateScanJob(kind, bags, bagLocations, targetBag)
    local job = {
        kind = kind,
        targetBag = targetBag,
        bags = bags,
        bagLocations = bagLocations,
        locations = {},
        bagIndex = 0,
        identities = {},
        identityToRef = {},
        catalogIds = {},
        packed = {},
        refCounts = {},
        slotRefs = {},
        slotCounts = {},
        changedSlots = {},
    }
    for index = 1, #bags do
        local location = bagLocations[bags[index]]
        if not job.refCounts[location] then
            job.locations[#job.locations + 1] = location
            job.refCounts[location] = {}
        end
    end
    return job
end

local function ProcessScanUpdate(job)
    local startedAt = GetScanTimeMilliseconds()
    local processed = 0
    local catalog = savedVariables.c
    while not catalogLookupReady do
        if catalogLookupNextId > #catalog then
            catalogLookupReady = true
        else
            local itemLink, flags = Codec.UnpackVariant(catalog[catalogLookupNextId], codecFields)
            if itemLink then AddCatalogLookup(BuildVariantIdentity(itemLink, flags), catalogLookupNextId) end
            catalogLookupNextId = catalogLookupNextId + 1
            processed = processed + 1
            if processed >= C.SCAN_MAX_SLOTS_PER_FRAME or GetScanTimeMilliseconds() - startedAt >= C.SCAN_BUDGET_MS then
                return false
            end
        end
    end
    while processed < C.SCAN_MAX_SLOTS_PER_FRAME do
        local bagId, slotIndex = GetNextScanSlot(job)
        if bagId then
            local changedSlots = job.changedSlots[bagId]
            if changedSlots then
                changedSlots[slotIndex] = nil
                if not next(changedSlots) then job.changedSlots[bagId] = nil end
            end
        else
            local changedSlots
            bagId, changedSlots = next(job.changedSlots)
            if not bagId then return true end
            slotIndex = next(changedSlots)
            changedSlots[slotIndex] = nil
            if not next(changedSlots) then job.changedSlots[bagId] = nil end
        end
        ProcessScanSlot(job, bagId, slotIndex)
        processed = processed + 1
        if GetScanTimeMilliseconds() - startedAt >= C.SCAN_BUDGET_MS then return false end
    end
    return false
end

CancelCharacterScan = function()
    CancelUpdate(C.CHARACTER_SCAN_UPDATE)
    characterScanJob = nil
end

CancelStorageScan = function()
    CancelUpdate(C.STORAGE_SCAN_UPDATE)
    storageScanJob = nil
end

local function OnCharacterScanUpdate()
    local job = characterScanJob
    if not job or not savedVariables or not savedVariables.e or not IsScanAccessible(job) then
        CancelCharacterScan()
        return
    end
    if browserBuildJob or categoryBuildJob then return end
    if not ProcessScanUpdate(job) then return end

    CancelCharacterScan()
    CommitCharacterScan(job)
end

local function OnStorageScanUpdate()
    local job = storageScanJob
    if not job or not savedVariables or not savedVariables.e or not IsScanAccessible(job) then
        CancelStorageScan()
        return
    end
    if browserBuildJob or categoryBuildJob then return end
    if not ProcessScanUpdate(job) then return end

    CancelStorageScan()
    CommitStorageScan(job)
end

StartCharacterScan = function()
    CancelCompaction()
    CancelCharacterScan()
    characterCacheReady = false
    if not savedVariables or not savedVariables.e then return end

    local bags, bagLocations = {}, {}
    if BAG_BACKPACK ~= nil then
        bags[#bags + 1] = BAG_BACKPACK
        bagLocations[BAG_BACKPACK] = "b"
    end
    if BAG_WORN ~= nil then
        bags[#bags + 1] = BAG_WORN
        bagLocations[BAG_WORN] = "w"
    end
    if BAG_VIRTUAL ~= nil then
        bags[#bags + 1] = BAG_VIRTUAL
        bagLocations[BAG_VIRTUAL] = "m"
    end
    if #bags == 0 then return end

    characterScanJob = CreateScanJob("character", bags, bagLocations)
    characterScanJob.characterKey = GetCurrentCharacterKey()
    EVENT_MANAGER:RegisterForUpdate(C.CHARACTER_SCAN_UPDATE, 0, OnCharacterScanUpdate)
end

StartStorageScan = function(location, targetBag)
    CancelCompaction()
    CancelStorageScan()
    if not savedVariables or not savedVariables.e then return end
    local bags = {}
    if location == "k" then
        for index = 1, #BANK_BAGS do bags[index] = BANK_BAGS[index] end
    elseif targetBag ~= nil then
        bags[1] = targetBag
    end
    if #bags == 0 then return end
    local bagLocations = {}
    for index = 1, #bags do bagLocations[bags[index]] = location end
    storageScanJob = CreateScanJob("storage", bags, bagLocations, targetBag)
    storageScanJob.location = location
    EVENT_MANAGER:RegisterForUpdate(C.STORAGE_SCAN_UPDATE, 0, OnStorageScanUpdate)
end

local function ScanBank()
    if not savedVariables or not savedVariables.e or not bankOpen then return end
    StartStorageScan("k")
end

local function ScanFurnitureVault()
    if not savedVariables or not savedVariables.e or not furnitureVaultOpen
        or BAG_FURNITURE_VAULT == nil then return end
    StartStorageScan("f", BAG_FURNITURE_VAULT)
end

local function ScanHouseBank()
    if not savedVariables or not savedVariables.e or not houseBankBag then return end
    StartStorageScan("h", houseBankBag)
end

local function OnInventorySlotUpdate(_, bagId, slotIndex)
    if not savedVariables.e or slotIndex == nil then return end
    local location = TRACKED_BAGS[bagId]
    if not location or (location == "k" and not bankOpen)
        or (location == "f" and not furnitureVaultOpen)
        or (location == "h" and bagId ~= houseBankBag) then return end
    if characterScanJob and characterScanJob.bagLocations[bagId] then
        TrackChangedSlot(characterScanJob, bagId, slotIndex)
        return
    end
    if storageScanJob and storageScanJob.bagLocations[bagId] then
        TrackChangedSlot(storageScanJob, bagId, slotIndex)
        return
    end
    if (location == "k" and not bankCacheReady)
        or (location == "f" and not furnitureVaultCacheReady)
        or (location == "h" and not houseBankCacheReady)
        or ((location == "b" or location == "w" or location == "m") and not characterCacheReady) then return end

    local ids = slotIds[bagId] or {}
    local counts = slotCounts[bagId] or {}
    slotIds[bagId], slotCounts[bagId] = ids, counts
    local oldId, oldCount = ids[slotIndex], counts[slotIndex] or 0
    local newId, newCount = ReadSlot(bagId, slotIndex)
    if oldId == newId and oldCount == newCount then return end

    CancelCompaction()
    ids[slotIndex], counts[slotIndex] = newId, newId and newCount or nil
    if oldId == newId then
        AdjustCount(location, newId, newCount - oldCount)
    else
        AdjustCount(location, oldId, -oldCount)
        AdjustCount(location, newId, newCount)
        if oldId and not aggregates[location][oldId] then catalogCompactionNeeded = true end
    end
    dirty[location] = true
    ScheduleFlush()
end

local function OnFullScanUpdate()
    CancelUpdate(C.FULL_SCAN_UPDATE)
    StartCharacterScan()
    if bankOpen then ScanBank() end
    if furnitureVaultOpen then ScanFurnitureVault() end
    if houseBankBag then ScanHouseBank() end
end

local function OnInventoryFullUpdate()
    if not savedVariables.e then return end
    CancelCompaction()
    CancelCharacterScan()
    CancelStorageScan()
    characterCacheReady, bankCacheReady, furnitureVaultCacheReady, houseBankCacheReady = false, false, false, false
    CancelUpdate(C.FULL_SCAN_UPDATE)
    EVENT_MANAGER:RegisterForUpdate(C.FULL_SCAN_UPDATE, C.RESCAN_DELAY_MS, OnFullScanUpdate)
end

local function OnBankScanUpdate()
    CancelUpdate(C.BANK_SCAN_UPDATE)
    if bankOpen then
        ScanBank()
    elseif furnitureVaultOpen then
        ScanFurnitureVault()
    elseif houseBankBag then
        ScanHouseBank()
    end
end

local function IsFurnitureVaultBag(bagId)
    if bagId == nil then return false end
    if type(IsFurnitureVault) == "function" then return IsFurnitureVault(bagId) == true end
    return BAG_FURNITURE_VAULT ~= nil and bagId == BAG_FURNITURE_VAULT
end

local function IsHouseStorageBag(bagId)
    if bagId == nil or IsFurnitureVaultBag(bagId) then return false end
    if type(IsHouseBankBag) == "function" then return IsHouseBankBag(bagId) == true end
    return BAG_HOUSE_BANK_ONE ~= nil and BAG_HOUSE_BANK_TEN ~= nil
        and bagId >= BAG_HOUSE_BANK_ONE and bagId <= BAG_HOUSE_BANK_TEN
end

local function SetOpenBankBag(bankBag)
    bankOpen = bankBag ~= nil and (bankBag == BAG_BANK or bankBag == BAG_SUBSCRIBER_BANK)
    furnitureVaultOpen = IsFurnitureVaultBag(bankBag)
    houseBankBag = IsHouseStorageBag(bankBag) and bankBag or nil
    bankCacheReady, furnitureVaultCacheReady, houseBankCacheReady = false, false, false
end

local function RefreshOpenBankBag()
    if IsBankOpen and IsBankOpen() then
        SetOpenBankBag(GetBankingBag and GetBankingBag() or BAG_BANK)
    else
        bankOpen, furnitureVaultOpen = false, false
        houseBankBag = nil
        bankCacheReady, furnitureVaultCacheReady, houseBankCacheReady = false, false, false
    end
end

local function OnOpenBank(_, bankBag)
    if not savedVariables.e then return end
    CancelStorageScan()
    if dirty.k or dirty.f or dirty.h then FlushDirty() end
    CancelCompaction()
    SetOpenBankBag(bankBag)
    CancelUpdate(C.BANK_SCAN_UPDATE)
    if bankOpen or furnitureVaultOpen or houseBankBag then
        EVENT_MANAGER:RegisterForUpdate(C.BANK_SCAN_UPDATE, C.RESCAN_DELAY_MS, OnBankScanUpdate)
    end
end

local function OnCloseBank()
    if not savedVariables.e then return end
    CancelUpdate(C.BANK_SCAN_UPDATE)
    CancelStorageScan()
    if dirty.k or dirty.f or dirty.h then FlushDirty() end
    CancelCompaction()
    Clear(aggregates.k)
    Clear(aggregates.f)
    Clear(aggregates.h)
    for index = 1, #BANK_BAGS do ClearBagCache(BANK_BAGS[index]) end
    if BAG_FURNITURE_VAULT ~= nil then ClearBagCache(BAG_FURNITURE_VAULT) end
    if houseBankBag then ClearBagCache(houseBankBag) end
    bankOpen, furnitureVaultOpen = false, false
    houseBankBag = nil
    bankCacheReady, furnitureVaultCacheReady, houseBankCacheReady = false, false, false
    ScheduleCompaction()
end

local function OnPlayerDeactivated()
    -- Preserve the last complete snapshots until activation can finish a new
    -- baseline. Slot events during loading must not write partial aggregates.
    playerActive, characterCacheReady = false, false
    CancelCompaction()
    CancelCharacterScan()
    CancelStorageScan()
    CancelUpdate(C.FLUSH_UPDATE)
    CancelUpdate(C.FULL_SCAN_UPDATE)
    CancelUpdate(C.BANK_SCAN_UPDATE)
    if dirty.b or dirty.w or dirty.k or dirty.m or dirty.f or dirty.h then FlushDirty() end
    OnCloseBank()
end

local function OnPlayerActivated()
    if not savedVariables or not savedVariables.e then return end
    playerActive = true
    RefreshOpenBankBag()
    StartCharacterScan()
    if bankOpen then ScanBank() end
    if furnitureVaultOpen then ScanFurnitureVault() end
    if houseBankBag then ScanHouseBank() end
end

local function RegisterEvents()
    if eventsRegistered or not EVENT_MANAGER then return end
    EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdate)
    EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE, EVENT_INVENTORY_FULL_UPDATE, OnInventoryFullUpdate)
    EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE, EVENT_OPEN_BANK, OnOpenBank)
    EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE, EVENT_CLOSE_BANK, OnCloseBank)
    EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)
    EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    eventsRegistered = true
end

local function UnregisterEvents()
    if not eventsRegistered or not EVENT_MANAGER then return end
    EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE, EVENT_INVENTORY_FULL_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE, EVENT_OPEN_BANK)
    EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE, EVENT_CLOSE_BANK)
    EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED)
    CancelUpdate(C.FLUSH_UPDATE)
    CancelUpdate(C.FULL_SCAN_UPDATE)
    CancelUpdate(C.BANK_SCAN_UPDATE)
    CancelCharacterScan()
    CancelStorageScan()
    eventsRegistered = false
end

local function ClearRuntime()
    characterCacheReady = false
    CancelCharacterScan()
    CancelStorageScan()
    CancelCompaction()
    ItemLocator.CancelBrowserSnapshotBuild()
    ItemLocator.CancelCategoryListBuild()
    Clear(aggregates.b)
    Clear(aggregates.w)
    Clear(aggregates.k)
    Clear(aggregates.m)
    Clear(aggregates.f)
    Clear(aggregates.h)
    for bagId in pairs(slotIds) do ClearBagCache(bagId) end
    Clear(slotIds)
    Clear(slotCounts)
    Clear(catalogIdentityToId)
    catalogLookupReady = false
    catalogLookupNextId = 1
    dirty.b, dirty.w, dirty.k, dirty.m, dirty.f, dirty.h = false, false, false, false, false, false
    bankOpen, furnitureVaultOpen = false, false
    houseBankBag = nil
    bankCacheReady, furnitureVaultCacheReady, houseBankCacheReady = false, false, false
end

local function DecodeLocation(encoded, callback)
    local counts = Codec.DecodeCounts(encoded or "", decodeScratch)
    if not counts then unavailableData = true return false end
    for catalogId, count in pairs(counts) do callback(catalogId, count) end
    return true
end

local function FormatItemName(itemLink)
    local name = GetItemLinkName and GetItemLinkName(itemLink) or ""
    if zo_strformat and SI_TOOLTIP_ITEM_NAME then name = zo_strformat(SI_TOOLTIP_ITEM_NAME, name) end
    return name
end

local function BuildGamepadCategoryIdsByLabel()
    local result = {}
    if not GetString then return result end
    local maximum = tonumber(GAMEPAD_ITEM_CATEGORY_COMPANION_WAIST) or 55
    for categoryId = 0, maximum do
        local label = GetString("SI_GAMEPADITEMCATEGORY", categoryId)
        if type(label) == "string" and label ~= "" then result[label] = categoryId end
    end
    return result
end

local function GetItemCategory(itemLink, categoryIdsByLabel)
    local itemType = 0
    local specializedItemType = 0
    if GetItemLinkItemType then itemType, specializedItemType = GetItemLinkItemType(itemLink) end
    categoryItemData.itemType = itemType
    categoryItemData.specializedItemType = specializedItemType
    categoryItemData.equipType = SafeNumber(GetItemLinkEquipType, itemLink)
    categoryItemData.armorType = SafeNumber(GetItemLinkArmorType, itemLink)
    categoryItemData.weaponType = SafeNumber(GetItemLinkWeaponType, itemLink)
    categoryItemData.actorCategory = SafeNumber(GetItemLinkActorCategory, itemLink)
    categoryItemData.itemLink = itemLink
    local category
    if ZO_InventoryUtils_Gamepad_GetBestItemCategoryDescription then
        category = ZO_InventoryUtils_Gamepad_GetBestItemCategoryDescription(categoryItemData)
    elseif GetString then
        category = GetString("SI_ITEMTYPE", itemType)
    else
        category = NGear.L("common.other")
    end
    local categoryId = categoryIdsByLabel[category]
    return category, categoryId ~= nil and ("g" .. tostring(categoryId)) or ("i" .. tostring(itemType))
end

function ItemLocator.UnpackCatalogEntry(catalogId)
    if not savedVariables or not savedVariables.c then return nil, nil end
    return Codec.UnpackVariant(savedVariables.c[catalogId], codecFields)
end

local function CreateBrowserRecord(catalogId, categoryIdsByLabel)
    local itemLink, flags = Codec.UnpackVariant(savedVariables.c[catalogId], codecFields)
    if not itemLink then
        unavailableData = true
        return nil
    end
    local name = FormatItemName(itemLink)
    local category, categoryKey = GetItemCategory(itemLink, categoryIdsByLabel)
    return {
        id = catalogId,
        link = itemLink,
        flags = flags,
        name = name,
        needle = NGear.Util.Lower(name),
        category = category,
        categoryKey = categoryKey,
        quality = SafeNumber(GetItemLinkDisplayQuality, itemLink),
        total = 0,
        locations = {},
    }
end

local function AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, name, kind, source, trackSources)
    local record = recordsById[catalogId]
    if not record then
        record = CreateBrowserRecord(catalogId, categoryIdsByLabel)
        if not record then return end
        if trackSources then record.sources = {} end
        recordsById[catalogId] = record
    end
    record.total = record.total + count
    local locations = record.locations
    local offset = #locations
    locations[offset + 1], locations[offset + 2] = name, kind
    locations[offset + 3], locations[offset + 4] = count, Number(source.t)
    if trackSources then record.sources[#record.sources + 1] = source end
end

local LOCATION_ORDER = { b = 1, w = 1, k = 2, m = 3, f = 4 }

local function LocationPrecedes(leftName, leftKind, rightName, rightKind)
    local leftOrder, rightOrder = LOCATION_ORDER[leftKind] or 5, LOCATION_ORDER[rightKind] or 5
    if leftOrder ~= rightOrder then return leftOrder < rightOrder end
    if leftOrder == 1 then
        local left, right = NGear.Util.Lower(leftName), NGear.Util.Lower(rightName)
        if left ~= right then return left < right end
        return leftKind < rightKind
    end
    if leftOrder == 5 then return Number(leftKind:sub(2)) < Number(rightKind:sub(2)) end
    return false
end

local function UpdateBrowserLocation(record, change, count)
    local locations, sources = record.locations, record.sources
    local insertion = #sources + 1
    for index = 1, #sources do
        local offset = (index - 1) * 4
        local kind = locations[offset + 2]
        if sources[index] == change.source and kind == change.kind then
            local delta = count - locations[offset + 3]
            if count > 0 then
                locations[offset + 1], locations[offset + 3], locations[offset + 4] = change.name, count, Number(change.source.t)
            else
                table.remove(sources, index)
                for _ = 1, 4 do table.remove(locations, offset + 1) end
            end
            return delta
        end
        if insertion > #sources and LocationPrecedes(change.name, change.kind, locations[offset + 1], kind) then
            insertion = index
        end
    end
    if count > 0 then
        local offset = (insertion - 1) * 4
        table.insert(sources, insertion, change.source)
        table.insert(locations, offset + 1, change.name)
        table.insert(locations, offset + 2, change.kind)
        table.insert(locations, offset + 3, count)
        table.insert(locations, offset + 4, Number(change.source.t))
    end
    return count
end

function ItemLocator.ApplyBrowserChanges(recordsById, changes)
    local deltas, categoryIdsByLabel = {}, nil
    local membershipChanged = false
    for _, change in ipairs(changes) do
        for id, count in pairs(change.counts) do
            local record = recordsById[id]
            if not record and count > 0 then
                categoryIdsByLabel = categoryIdsByLabel or BuildGamepadCategoryIdsByLabel()
                record = CreateBrowserRecord(id, categoryIdsByLabel)
                if record then
                    record.sources = {}
                    recordsById[id] = record
                    membershipChanged = true
                end
            end
            if record then
                local delta = UpdateBrowserLocation(record, change, count)
                record.total = record.total + delta
                deltas[id] = (deltas[id] or 0) + delta
            end
        end
    end
    -- A move can remove and then re-add the same variant within one batch.
    for id in pairs(deltas) do
        if recordsById[id].total == 0 then
            recordsById[id] = nil
            membershipChanged = true
        end
    end
    return membershipChanged, deltas
end

function ItemLocator.InitializeSavedVariables()
    savedVariables = NGear.Settings.GetAccountWideSection(C.NAMESPACE)
    EnsureSchema()
end

function ItemLocator.Initialize()
    if initialized then return end
    initialized = true
    playerActive = true
    BuildBagLists()
    if savedVariables.e then
        RegisterEvents()
        RefreshOpenBankBag()
        StartCharacterScan()
        if bankOpen then ScanBank() end
        if furnitureVaultOpen then ScanFurnitureVault() end
        if houseBankBag then ScanHouseBank() end
    end
end

function ItemLocator.IsEnabled()
    return savedVariables and savedVariables.e == true
end

function ItemLocator.SetEnabled(value)
    if not savedVariables then return end
    value = value == true
    if savedVariables.e == value then return end
    savedVariables.e = value
    if value then
        playerActive = true
        BuildBagLists()
        RegisterEvents()
        RefreshOpenBankBag()
        StartCharacterScan()
        if bankOpen then ScanBank() end
        if furnitureVaultOpen then ScanFurnitureVault() end
        if houseBankBag then ScanHouseBank() end
    else
        CancelUpdate(C.FLUSH_UPDATE)
        if dirty.b or dirty.w or dirty.k or dirty.m or dirty.f or dirty.h then FlushDirty() end
        UnregisterEvents()
        ClearRuntime()
        NotifyDataChanged()
    end
    RequestPrioritySave()
end

function ItemLocator.ClearData()
    if not savedVariables then return end
    savedVariables.c = {}
    savedVariables.p = {}
    savedVariables.k = { t = 0, p = {} }
    savedVariables.m = { t = 0, p = {} }
    savedVariables.f = { t = 0, p = {} }
    savedVariables.h = {}
    catalogCompactionNeeded = false
    ClearRuntime()
    if savedVariables.e then
        BuildBagLists()
        RegisterEvents()
        RefreshOpenBankBag()
        StartCharacterScan()
        if bankOpen then ScanBank() end
        if furnitureVaultOpen then ScanFurnitureVault() end
        if houseBankBag then ScanHouseBank() end
    end
    RequestPrioritySave()
    NotifyDataChanged()
end

function ItemLocator.HasData()
    if not savedVariables then return false end
    if type(savedVariables.k) == "table" and #savedVariables.k.p > 0 then return true end
    if type(savedVariables.m) == "table" and #savedVariables.m.p > 0 then return true end
    if type(savedVariables.f) == "table" and #savedVariables.f.p > 0 then return true end
    for _, record in pairs(savedVariables.h) do
        if type(record) == "table" and #record.p > 0 then return true end
    end
    for _, record in pairs(savedVariables.p) do
        if type(record) == "table" and (#record.b > 0 or #record.w > 0) then return true end
    end
    return false
end

function ItemLocator.HasUnavailableData()
    return unavailableData
end

function ItemLocator.GetMarketPriceData(itemLink)
    local priceApi = rawget(_G, "TSCPriceDataAPI")
    if type(priceApi) ~= "table" or type(priceApi.GetItemData) ~= "function" then return nil end
    local succeeded, itemData = pcall(priceApi.GetItemData, priceApi, itemLink)
    if not succeeded or itemData == priceApi.LOADING or type(itemData) ~= "table" then return nil end
    local minimum = tonumber(itemData.commonMin or itemData.legacyMin)
    local average = tonumber(itemData.avgPrice or itemData.legacyAvg)
    local maximum = tonumber(itemData.commonMax or itemData.legacyMax)
    if not minimum or not average or not maximum then return nil end
    return minimum, average, maximum
end

function ItemLocator.IsCategoryVisible(categoryKey)
    return not savedVariables or savedVariables.x[categoryKey] ~= true
end

function ItemLocator.SetCategoryVisible(categoryKey, visible)
    if not savedVariables or type(categoryKey) ~= "string" or categoryKey == "" then return end
    if visible == false then
        savedVariables.x[categoryKey] = true
    else
        savedVariables.x[categoryKey] = nil
    end
    RequestPrioritySave()
    NotifyDataChanged()
end

function ItemLocator.ResetCategoryVisibility()
    if not savedVariables then return end
    savedVariables.x = {}
    RequestPrioritySave()
    NotifyDataChanged()
end

function ItemLocator.ResetDisplaySettings()
    local settings = GetDisplaySettings()
    for key, value in pairs(DISPLAY_DEFAULTS) do settings[key] = value end
    RefreshDisplay()
end

function ItemLocator.GetHorizontalPosition() return GetDisplaySettings().x end
function ItemLocator.SetHorizontalPosition(value) GetDisplaySettings().x = NGear.Util.Clamp(value, 0, 100); RefreshDisplay() end
function ItemLocator.GetVerticalPosition() return GetDisplaySettings().y end
function ItemLocator.SetVerticalPosition(value) GetDisplaySettings().y = NGear.Util.Clamp(value, 0, 100); RefreshDisplay() end
function ItemLocator.GetFontChoices() return NGear.Util.GetFontChoices() end
function ItemLocator.GetFontChoiceNames() return NGear.Util.GetFontChoiceNames() end
function ItemLocator.GetFont() return GetDisplaySettings().f end
function ItemLocator.SetFont(value) if not NGear.Util.IsFontChoice(value) then value = DISPLAY_DEFAULTS.f end; GetDisplaySettings().f = value; RefreshDisplay() end
function ItemLocator.GetScale() return GetDisplaySettings().s end
function ItemLocator.SetScale(value) GetDisplaySettings().s = NGear.Util.Clamp(NGear.Util.Round(value), C.DISPLAY_SCALE_MIN, C.DISPLAY_SCALE_MAX); RefreshDisplay() end
function ItemLocator.GetScaleMin() return C.DISPLAY_SCALE_MIN end
function ItemLocator.GetScaleMax() return C.DISPLAY_SCALE_MAX end
function ItemLocator.GetBackgroundOpacity() return GetDisplaySettings().o end
function ItemLocator.SetBackgroundOpacity(value) GetDisplaySettings().o = NGear.Util.Clamp(NGear.Util.Round(value), C.DISPLAY_OPACITY_MIN, C.DISPLAY_OPACITY_MAX); RefreshDisplay() end
function ItemLocator.GetBackgroundOpacityMin() return C.DISPLAY_OPACITY_MIN end
function ItemLocator.GetBackgroundOpacityMax() return C.DISPLAY_OPACITY_MAX end
function ItemLocator.GetSortMode() return GetDisplaySettings().r end
function ItemLocator.SetSortMode(value)
    GetDisplaySettings().r = Number(value) == C.SORT_QUALITY and C.SORT_QUALITY or C.SORT_ALPHABETICAL
    RequestPrioritySave()
end

function ItemLocator.GetHorizontalPositionLabel() return NGear.L("item_locator.horizontal_position_label") end
function ItemLocator.GetHorizontalPositionTooltip() return NGear.L("item_locator.horizontal_position_tooltip") end
function ItemLocator.GetVerticalPositionLabel() return NGear.L("item_locator.vertical_position_label") end
function ItemLocator.GetVerticalPositionTooltip() return NGear.L("item_locator.vertical_position_tooltip") end
function ItemLocator.GetFontLabel() return NGear.L("item_locator.font_label") end
function ItemLocator.GetFontTooltip() return NGear.L("item_locator.font_tooltip") end
function ItemLocator.GetScaleLabel() return NGear.L("item_locator.scale_label") end
function ItemLocator.GetScaleTooltip() return NGear.L("item_locator.scale_tooltip") end
function ItemLocator.GetBackgroundOpacityLabel() return NGear.L("item_locator.background_opacity_label") end
function ItemLocator.GetBackgroundOpacityTooltip() return NGear.L("item_locator.background_opacity_tooltip") end

local function FormatRosterDate(timestamp)
    if not GetDateElementsFromTimestamp then
        return GetDateStringFromTimestamp and GetDateStringFromTimestamp(timestamp) or tostring(timestamp)
    end
    local year, month, day = GetDateElementsFromTimestamp(timestamp)
    local monthName = tostring(month or "")
    local monthIndex = 0
    for abbreviation in string.gmatch(NGear.L("item_locator.date_month_abbreviations"), "[^|]+") do
        monthIndex = monthIndex + 1
        if monthIndex == month then
            monthName = abbreviation
            break
        end
    end
    return NGear.L("item_locator.roster_date", string.format("%02d", day or 0), monthName, tostring(year or ""))
end

local function AddTooltipRosterLine(lines, name, timestamp)
    timestamp = Number(timestamp)
    local status = timestamp > 0 and FormatRosterDate(timestamp) or NGear.L("item_locator.roster_not_indexed")
    lines[#lines + 1] = NGear.L("item_locator.roster_scanned", name, status)
end

local function AddHouseStorageEntry(storage, seen, bagId)
    bagId = Number(bagId)
    if bagId <= 0 or seen[bagId] then return end

    local record = savedVariables and savedVariables.h
        and (savedVariables.h[bagId] or savedVariables.h[tostring(bagId)])
    local collectibleId = GetCollectibleForBag and Number(GetCollectibleForBag(bagId)) or 0
    local active = type(record) == "table"
    if not active and collectibleId > 0 then
        active = type(IsCollectibleUnlocked) ~= "function" or IsCollectibleUnlocked(collectibleId) == true
    end
    if not active then return end

    seen[bagId] = true
    storage[#storage + 1] = {
        b = bagId,
        n = GetHouseStorageName(bagId),
        t = type(record) == "table" and record.t or 0,
    }
end

local function GetActiveCharacterRoster()
    local roster = {}
    if type(GetNumCharacters) ~= "function" or type(GetCharacterInfo) ~= "function" then return roster end

    for index = 1, Number(GetNumCharacters()) do
        local name, _, _, _, _, _, characterId = GetCharacterInfo(index)
        local key = tostring(characterId or "")
        if key ~= "" then
            local record = savedVariables and savedVariables.p and savedVariables.p[key]
            roster[#roster + 1] = {
                k = key,
                n = GetCharacterName(name),
                t = type(record) == "table" and Number(record.t) or 0,
            }
        end
    end
    table.sort(roster, function(left, right)
        local leftName, rightName = NGear.Util.Lower(left.n), NGear.Util.Lower(right.n)
        return leftName == rightName and left.k < right.k or leftName < rightName
    end)
    return roster
end

function ItemLocator.GetRosterTooltip()
    local accountLines, characterLines = {}, {}
    AddTooltipRosterLine(accountLines, GetBankName(), savedVariables and savedVariables.k and savedVariables.k.t)
    AddTooltipRosterLine(accountLines, GetCraftBagName(), savedVariables and savedVariables.m and savedVariables.m.t)

    local storage, seenStorage = {}, {}
    if type(BAG_HOUSE_BANK_ONE) == "number" and type(BAG_HOUSE_BANK_TEN) == "number" then
        for bagId = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do
            AddHouseStorageEntry(storage, seenStorage, bagId)
        end
    end
    if savedVariables and savedVariables.h then
        for bagId in pairs(savedVariables.h) do
            AddHouseStorageEntry(storage, seenStorage, bagId)
        end
    end
    table.sort(storage, function(left, right)
        local leftName, rightName = NGear.Util.Lower(left.n), NGear.Util.Lower(right.n)
        return leftName == rightName and left.b < right.b or leftName < rightName
    end)
    for index = 1, #storage do
        local entry = storage[index]
        AddTooltipRosterLine(accountLines, entry.n, entry.t)
    end
    AddTooltipRosterLine(accountLines, GetFurnitureVaultName(), savedVariables and savedVariables.f and savedVariables.f.t)

    local roster = GetActiveCharacterRoster()
    for index = 1, #roster do
        local entry = roster[index]
        AddTooltipRosterLine(characterLines, entry.n, entry.t)
    end

    local lines = { NGear.L("ui.navigation.item_locator_tooltip"), "" }
    for index = 1, #accountLines do lines[#lines + 1] = accountLines[index] end
    if #accountLines > 0 and #characterLines > 0 then lines[#lines + 1] = "" end
    for index = 1, #characterLines do lines[#lines + 1] = characterLines[index] end
    return table.concat(lines, "\n")
end

function ItemLocator.BuildBrowserRecords(output, browserIndex)
    output = output or {}
    Clear(output)
    if not savedVariables then return output end
    unavailableData = false
    local recordsById = browserIndex or {}
    Clear(recordsById)
    local categoryIdsByLabel = BuildGamepadCategoryIdsByLabel()
    local characters = {}
    for key, record in pairs(savedVariables.p) do
        if type(record) == "table" then
            characters[#characters + 1] = { k = key, r = record, n = GetCharacterName(record.n) }
        end
    end
    table.sort(characters, function(left, right)
        return NGear.Util.Lower(left.n) < NGear.Util.Lower(right.n)
    end)
    for index = 1, #characters do
        local character = characters[index]
        DecodeLocation(character.r.b, function(catalogId, count)
            AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, character.n, "b", character.r, browserIndex)
        end)
        DecodeLocation(character.r.w, function(catalogId, count)
            AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, character.n, "w", character.r, browserIndex)
        end)
    end
    DecodeLocation(savedVariables.k.p, function(catalogId, count)
        AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, "", "k", savedVariables.k, browserIndex)
    end)
    DecodeLocation(savedVariables.m.p, function(catalogId, count)
        AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, "", "m", savedVariables.m, browserIndex)
    end)
    DecodeLocation(savedVariables.f.p, function(catalogId, count)
        AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, "", "f", savedVariables.f, browserIndex)
    end)
    local houseRecords = {}
    for bagId, record in pairs(savedVariables.h) do
        if type(record) == "table" then houseRecords[#houseRecords + 1] = { b = Number(bagId), r = record } end
    end
    table.sort(houseRecords, function(left, right) return left.b < right.b end)
    for index = 1, #houseRecords do
        local house = houseRecords[index]
        if house.b > 0 then
            local storageName = GetHouseStorageName(house.b)
            DecodeLocation(house.r.p, function(catalogId, count)
                AddBrowserLocation(recordsById, categoryIdsByLabel, catalogId, count, storageName, "h" .. tostring(house.b), house.r, browserIndex)
            end)
        end
    end
    for _, record in pairs(recordsById) do output[#output + 1] = record end
    if browserIndex then return output end
    table.sort(output, function(left, right)
        if left.category ~= right.category then return left.category < right.category end
        if left.name ~= right.name then return left.name < right.name end
        return left.id < right.id
    end)
    return output
end

function ItemLocator.BuildCategoryList(output)
    output = output or {}
    Clear(output)
    if not savedVariables then return output end
    unavailableData = false
    local categoryIdsByLabel = BuildGamepadCategoryIdsByLabel()
    local seenIds, seenCategories = {}, {}
    local function AddPayloadCategories(payload)
        local counts = Codec.DecodeCounts(payload or {}, decodeScratch)
        if not counts then unavailableData = true return end
        for catalogId in pairs(counts) do
            if not seenIds[catalogId] then
                seenIds[catalogId] = true
                local itemLink = Codec.UnpackVariant(savedVariables.c[catalogId], codecFields)
                if itemLink then
                    local label, key = GetItemCategory(itemLink, categoryIdsByLabel)
                    if not seenCategories[key] then
                        seenCategories[key] = true
                        output[#output + 1] = { key = key, label = label }
                    end
                else
                    unavailableData = true
                end
            end
        end
    end
    for _, record in pairs(savedVariables.p) do
        if type(record) == "table" then
            AddPayloadCategories(record.b)
            AddPayloadCategories(record.w)
        end
    end
    AddPayloadCategories(savedVariables.k.p)
    AddPayloadCategories(savedVariables.m.p)
    AddPayloadCategories(savedVariables.f.p)
    for bagId, record in pairs(savedVariables.h) do
        if Number(bagId) > 0 and type(record) == "table" then AddPayloadCategories(record.p) end
    end
    table.sort(output, function(left, right)
        return NGear.Util.Lower(left.label) < NGear.Util.Lower(right.label)
    end)
    return output
end

local function CollectCanonicalLocations()
    local locations = {}
    if not savedVariables then return locations end
    local characters = {}
    for key, record in pairs(savedVariables.p) do
        if type(record) == "table" then
            characters[#characters + 1] = { k = key, r = record, n = GetCharacterName(record.n) }
        end
    end
    table.sort(characters, function(left, right)
        return NGear.Util.Lower(left.n) < NGear.Util.Lower(right.n)
    end)
    for index = 1, #characters do
        local character = characters[index]
        if #character.r.b > 0 then
            locations[#locations + 1] = { source = character.r, kind = "b", name = character.n, payload = character.r.b }
        end
        if #character.r.w > 0 then
            locations[#locations + 1] = { source = character.r, kind = "w", name = character.n, payload = character.r.w }
        end
    end
    if #savedVariables.k.p > 0 then
        locations[#locations + 1] = { source = savedVariables.k, kind = "k", name = "", payload = savedVariables.k.p }
    end
    if #savedVariables.m.p > 0 then
        locations[#locations + 1] = { source = savedVariables.m, kind = "m", name = "", payload = savedVariables.m.p }
    end
    if #savedVariables.f.p > 0 then
        locations[#locations + 1] = { source = savedVariables.f, kind = "f", name = "", payload = savedVariables.f.p }
    end
    local houseRecords = {}
    for bagId, record in pairs(savedVariables.h) do
        if type(record) == "table" and #record.p > 0 then
            local numericBagId = Number(bagId)
            if numericBagId > 0 then
                houseRecords[#houseRecords + 1] = { b = numericBagId, r = record }
            end
        end
    end
    table.sort(houseRecords, function(left, right) return left.b < right.b end)
    for index = 1, #houseRecords do
        local house = houseRecords[index]
        locations[#locations + 1] = {
            source = house.r,
            kind = "h" .. tostring(house.b),
            name = GetHouseStorageName(house.b),
            payload = house.r.p,
        }
    end
    return locations
end

local function EnsureSnapshotCategory(snapshot, label, key, sampleId)
    local catIdx = snapshot.catKeyToIndex[key]
    if catIdx then return catIdx end
    catIdx = #snapshot.catLabels + 1
    snapshot.catLabels[catIdx] = label
    snapshot.catKeys[catIdx] = key
    snapshot.catLower[catIdx] = NGear.Util.Lower(label)
    snapshot.catSampleId[catIdx] = sampleId
    snapshot.catKeyToIndex[key] = catIdx
    return catIdx
end

local function CreateEmptySnapshot(locations)
    return {
        count = 0,
        ids = {},
        idToIndex = {},
        names = {},
        needles = {},
        catIndices = {},
        qualities = {},
        totals = {},
        loc1 = {},
        cnt1 = {},
        extraHead = {},
        extraLoc = {},
        extraCnt = {},
        extraNext = {},
        locations = locations or {},
        catLabels = {},
        catKeys = {},
        catLower = {},
        catSampleId = {},
        catKeyToIndex = {},
        locationOrderDirty = false,
    }
end

function ItemLocator.CancelBrowserSnapshotBuild()
    CancelUpdate(C.BROWSER_BUILD_UPDATE)
    browserBuildJob = nil
end

local function StepBrowserSnapshotBuild()
    local job = browserBuildJob
    if not job or not savedVariables then
        ItemLocator.CancelBrowserSnapshotBuild()
        return
    end
    local startedAt = GetScanTimeMilliseconds()
    local snapshot = job.snapshot

    if job.stage == "decode" then
        local locations = snapshot.locations
        local idToIndex = snapshot.idToIndex
        local ids = snapshot.ids
        local totals = snapshot.totals
        local loc1 = snapshot.loc1
        local cnt1 = snapshot.cnt1
        local extraHead = snapshot.extraHead
        local extraTail = job.extraTail
        local extraLoc = snapshot.extraLoc
        local extraCnt = snapshot.extraCnt
        local extraNext = snapshot.extraNext

        while job.locationIndex <= #locations do
            local locIdx = job.locationIndex
            job.locationIndex = locIdx + 1
            local location = locations[locIdx]
            local counts = Codec.DecodeCounts(location.payload or {}, decodeScratch)
            location.payload = nil
            if not counts then
                unavailableData = true
            else
                for catalogId, count in pairs(counts) do
                    local idx = idToIndex[catalogId]
                    if not idx then
                        idx = snapshot.count + 1
                        snapshot.count = idx
                        idToIndex[catalogId] = idx
                        ids[idx] = catalogId
                        totals[idx] = count
                        loc1[idx] = locIdx
                        cnt1[idx] = count
                    else
                        totals[idx] = totals[idx] + count
                        local node = #extraLoc + 1
                        extraLoc[node] = locIdx
                        extraCnt[node] = count
                        local tail = extraTail[idx]
                        if tail then
                            extraNext[tail] = node
                        else
                            extraHead[idx] = node
                        end
                        extraTail[idx] = node
                    end
                end
            end
            if GetScanTimeMilliseconds() - startedAt >= C.BROWSER_BUILD_BUDGET_MS then
                return
            end
        end
        job.extraTail = nil
        job.stage = "meta"
    end

    if job.stage == "meta" then
        local ids = snapshot.ids
        local names = snapshot.names
        local needles = snapshot.needles
        local catIndices = snapshot.catIndices
        local qualities = snapshot.qualities
        local catalog = savedVariables.c
        local categoryIdsByLabel = job.categoryIdsByLabel
        local formattedNames = job.formattedNames
        local loweredNames = job.loweredNames
        local processed = 0
        while job.metaIndex <= snapshot.count and processed < C.BROWSER_BUILD_MAX_ITEMS_PER_FRAME do
            local idx = job.metaIndex
            job.metaIndex = idx + 1
            local catalogId = ids[idx]
            local itemLink = Codec.UnpackVariant(catalog[catalogId], codecFields)
            if not itemLink then
                unavailableData = true
                catIndices[idx] = 0
                snapshot.idToIndex[catalogId] = nil
            else
                local rawName = GetItemLinkName and GetItemLinkName(itemLink) or ""
                local name = formattedNames[rawName]
                if not name then
                    name = (zo_strformat and SI_TOOLTIP_ITEM_NAME) and zo_strformat(SI_TOOLTIP_ITEM_NAME, rawName) or rawName
                    formattedNames[rawName] = name
                end
                local needle = loweredNames[name]
                if not needle then
                    needle = NGear.Util.Lower(name)
                    loweredNames[name] = needle
                end
                local category, categoryKey = GetItemCategory(itemLink, categoryIdsByLabel)
                names[idx] = name
                needles[idx] = needle
                catIndices[idx] = EnsureSnapshotCategory(snapshot, category, categoryKey, catalogId)
                qualities[idx] = SafeNumber(GetItemLinkDisplayQuality, itemLink)
            end
            processed = processed + 1
            if GetScanTimeMilliseconds() - startedAt >= C.BROWSER_BUILD_BUDGET_MS then
                return
            end
        end
        if job.metaIndex <= snapshot.count then return end
    end

    local onComplete = job.onComplete
    ItemLocator.CancelBrowserSnapshotBuild()
    if onComplete then onComplete(snapshot) end
end

function ItemLocator.StartBrowserSnapshotBuild(onComplete)
    ItemLocator.CancelBrowserSnapshotBuild()
    CancelCompaction()
    unavailableData = false
    if not savedVariables then
        if onComplete then onComplete(CreateEmptySnapshot({})) end
        return
    end
    local locations = CollectCanonicalLocations()
    local snapshot = CreateEmptySnapshot(locations)
    if #locations == 0 then
        if onComplete then onComplete(snapshot) end
        return
    end
    browserBuildJob = {
        stage = "decode",
        locationIndex = 1,
        metaIndex = 1,
        snapshot = snapshot,
        extraTail = {},
        categoryIdsByLabel = BuildGamepadCategoryIdsByLabel(),
        formattedNames = {},
        loweredNames = {},
        onComplete = onComplete,
    }
    if EVENT_MANAGER and EVENT_MANAGER.RegisterForUpdate then
        EVENT_MANAGER:RegisterForUpdate(C.BROWSER_BUILD_UPDATE, 0, StepBrowserSnapshotBuild)
    else
        while browserBuildJob do StepBrowserSnapshotBuild() end
    end
end

function ItemLocator.PopulateSnapshotLocations(snapshot, idx, output)
    Clear(output)
    if not snapshot or not idx then return output end
    local locations = snapshot.locations
    local firstLocIdx = snapshot.loc1[idx]
    if firstLocIdx then
        local loc = locations[firstLocIdx]
        if loc then
            output[1], output[2], output[3], output[4] = loc.name, loc.kind, snapshot.cnt1[idx], 0
        end
    end
    local node = snapshot.extraHead[idx]
    local extraLoc, extraCnt, extraNext = snapshot.extraLoc, snapshot.extraCnt, snapshot.extraNext
    while node do
        local loc = locations[extraLoc[node]]
        if loc then
            local offset = #output
            output[offset + 1], output[offset + 2] = loc.name, loc.kind
            output[offset + 3], output[offset + 4] = extraCnt[node], 0
        end
        node = extraNext[node]
    end
    if snapshot.locationOrderDirty and #output > 4 then
        local entries = {}
        for offset = 1, #output, 4 do
            entries[#entries + 1] = { output[offset], output[offset + 1], output[offset + 2], output[offset + 3] }
        end
        table.sort(entries, function(left, right)
            return LocationPrecedes(left[1], left[2], right[1], right[2])
        end)
        Clear(output)
        for index = 1, #entries do
            local entry = entries[index]
            local offset = (index - 1) * 4
            output[offset + 1], output[offset + 2] = entry[1], entry[2]
            output[offset + 3], output[offset + 4] = entry[3], entry[4]
        end
    end
    return output
end

local function FindOrAddSnapshotLocation(snapshot, change)
    local locations = snapshot.locations
    for index = 1, #locations do
        local loc = locations[index]
        if loc.source == change.source and loc.kind == change.kind then
            loc.name = change.name
            return index
        end
    end
    local nextIndex = #locations + 1
    locations[nextIndex] = { source = change.source, kind = change.kind, name = change.name }
    snapshot.locationOrderDirty = true
    return nextIndex
end

local function UpdateSnapshotRecordLocation(snapshot, idx, locIdx, newCount)
    local loc1, cnt1 = snapshot.loc1, snapshot.cnt1
    local extraHead, extraLoc, extraCnt, extraNext = snapshot.extraHead, snapshot.extraLoc, snapshot.extraCnt, snapshot.extraNext
    if loc1[idx] == locIdx then
        local oldCount = cnt1[idx] or 0
        local delta = newCount - oldCount
        if newCount > 0 then
            cnt1[idx] = newCount
        else
            local head = extraHead[idx]
            if head then
                loc1[idx], cnt1[idx] = extraLoc[head], extraCnt[head]
                extraHead[idx] = extraNext[head]
                extraNext[head] = nil
            else
                loc1[idx], cnt1[idx] = nil, 0
            end
        end
        return delta
    end

    local prevNode
    local node = extraHead[idx]
    while node do
        if extraLoc[node] == locIdx then
            local oldCount = extraCnt[node] or 0
            local delta = newCount - oldCount
            if newCount > 0 then
                extraCnt[node] = newCount
            else
                if prevNode then
                    extraNext[prevNode] = extraNext[node]
                else
                    extraHead[idx] = extraNext[node]
                end
                extraNext[node] = nil
            end
            return delta
        end
        prevNode = node
        node = extraNext[node]
    end

    if newCount <= 0 then return 0 end
    if not loc1[idx] then
        loc1[idx], cnt1[idx] = locIdx, newCount
    else
        local newNode = #extraLoc + 1
        extraLoc[newNode], extraCnt[newNode] = locIdx, newCount
        if prevNode then
            extraNext[prevNode] = newNode
        else
            extraHead[idx] = newNode
        end
    end
    return newCount
end

function ItemLocator.ApplyBrowserSnapshotChanges(snapshot, changes)
    local deltas, categoryIdsByLabel = {}, nil
    local membershipChanged = false
    local catalog = savedVariables and savedVariables.c
    for _, change in ipairs(changes) do
        local locIdx = FindOrAddSnapshotLocation(snapshot, change)
        for id, count in pairs(change.counts) do
            local idx = snapshot.idToIndex[id]
            if not idx and count > 0 and catalog then
                local itemLink = Codec.UnpackVariant(catalog[id], codecFields)
                if itemLink then
                    categoryIdsByLabel = categoryIdsByLabel or BuildGamepadCategoryIdsByLabel()
                    local name = FormatItemName(itemLink)
                    local category, categoryKey = GetItemCategory(itemLink, categoryIdsByLabel)
                    idx = snapshot.count + 1
                    snapshot.count = idx
                    snapshot.idToIndex[id] = idx
                    snapshot.ids[idx] = id
                    snapshot.names[idx] = name
                    snapshot.needles[idx] = NGear.Util.Lower(name)
                    snapshot.catIndices[idx] = EnsureSnapshotCategory(snapshot, category, categoryKey, id)
                    snapshot.qualities[idx] = SafeNumber(GetItemLinkDisplayQuality, itemLink)
                    snapshot.totals[idx] = 0
                    membershipChanged = true
                end
            end
            if idx then
                local delta = UpdateSnapshotRecordLocation(snapshot, idx, locIdx, count)
                snapshot.totals[idx] = snapshot.totals[idx] + delta
                deltas[id] = (deltas[id] or 0) + delta
            end
        end
    end
    for id in pairs(deltas) do
        local idx = snapshot.idToIndex[id]
        if idx and snapshot.totals[idx] <= 0 then
            snapshot.totals[idx] = 0
            snapshot.catIndices[idx] = 0
            snapshot.idToIndex[id] = nil
            membershipChanged = true
        end
    end
    return membershipChanged, deltas
end

function ItemLocator.CancelCategoryListBuild()
    CancelUpdate(C.CATEGORY_BUILD_UPDATE)
    categoryBuildJob = nil
end

local function StepCategoryListBuild()
    local job = categoryBuildJob
    if not job or not savedVariables then
        ItemLocator.CancelCategoryListBuild()
        return
    end
    local startedAt = GetScanTimeMilliseconds()

    if job.stage == "decode" then
        local locations = job.locations
        local seenIds, idList = job.seenIds, job.idList
        while job.locationIndex <= #locations do
            local location = locations[job.locationIndex]
            job.locationIndex = job.locationIndex + 1
            local counts = Codec.DecodeCounts(location.payload or {}, decodeScratch)
            location.payload = nil
            if not counts then
                unavailableData = true
            else
                for catalogId in pairs(counts) do
                    if not seenIds[catalogId] then
                        seenIds[catalogId] = true
                        idList[#idList + 1] = catalogId
                    end
                end
            end
            if GetScanTimeMilliseconds() - startedAt >= C.BROWSER_BUILD_BUDGET_MS then return end
        end
        job.seenIds = nil
        job.locations = nil
        job.stage = "resolve"
    end

    if job.stage == "resolve" then
        local idList = job.idList
        local catalog = savedVariables.c
        local seenCategories = job.seenCategories
        local output = job.output
        local categoryIdsByLabel = job.categoryIdsByLabel
        local processed = 0
        while job.resolveIndex <= #idList and processed < C.CATEGORY_BUILD_MAX_ITEMS_PER_FRAME do
            local catalogId = idList[job.resolveIndex]
            job.resolveIndex = job.resolveIndex + 1
            local itemLink = Codec.UnpackVariant(catalog[catalogId], codecFields)
            if itemLink then
                local label, key = GetItemCategory(itemLink, categoryIdsByLabel)
                if not seenCategories[key] then
                    seenCategories[key] = true
                    output[#output + 1] = { key = key, label = label }
                end
            else
                unavailableData = true
            end
            processed = processed + 1
            if GetScanTimeMilliseconds() - startedAt >= C.BROWSER_BUILD_BUDGET_MS then return end
        end
        if job.resolveIndex <= #idList then return end
    end

    local output, onComplete = job.output, job.onComplete
    ItemLocator.CancelCategoryListBuild()
    table.sort(output, function(left, right)
        return NGear.Util.Lower(left.label) < NGear.Util.Lower(right.label)
    end)
    if onComplete then onComplete(output) end
end

function ItemLocator.StartCategoryListBuild(onComplete)
    ItemLocator.CancelCategoryListBuild()
    CancelCompaction()
    unavailableData = false
    if not savedVariables then
        if onComplete then onComplete({}) end
        return
    end
    local locations = CollectCanonicalLocations()
    if #locations == 0 then
        if onComplete then onComplete({}) end
        return
    end
    categoryBuildJob = {
        stage = "decode",
        locationIndex = 1,
        resolveIndex = 1,
        locations = locations,
        seenIds = {},
        idList = {},
        seenCategories = {},
        output = {},
        categoryIdsByLabel = BuildGamepadCategoryIdsByLabel(),
        onComplete = onComplete,
    }
    if EVENT_MANAGER and EVENT_MANAGER.RegisterForUpdate then
        EVENT_MANAGER:RegisterForUpdate(C.CATEGORY_BUILD_UPDATE, 0, StepCategoryListBuild)
    else
        while categoryBuildJob do StepCategoryListBuild() end
    end
end

ItemLocator._BuildVariantIdentity = BuildVariantIdentity
ItemLocator._FormatRosterDate = FormatRosterDate
ItemLocator.GetHouseStorageName = GetHouseStorageName
ItemLocator.GetFurnitureVaultName = GetFurnitureVaultName
ItemLocator.GetCraftBagName = GetCraftBagName
