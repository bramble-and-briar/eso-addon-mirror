-- BetterCharacterOverviewScanActions.lua: the scans that fill the saved variables: currencies, bags, bank, storage, houses, guild listings, sale mail.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local CharacterId = I.CharacterId
local CharacterName = I.CharacterName
local Count = I.Count
local ListingLog = I.ListingLog
local LogOn = I.LogOn
local Now = I.Now
local Trim = I.Trim
-- @imports end

-- Account-wide currencies are intentionally excluded. Better Character
-- Overview only aggregates currencies that can differ by character, plus
-- their banked amounts.
local CHARACTER_CURRENCY_DEFINITIONS = {
    {
        constantName = "CURT_MONEY",
        fallbackName = "GOLD",
    },
    {
        constantName = "CURT_ALLIANCE_POINTS",
        fallbackName = "ALLIANCE POINTS",
    },
    {
        constantName = "CURT_TELVAR_STONES",
        fallbackName = "TEL VAR STONES",
    },
    {
        constantName = "CURT_WRIT_VOUCHERS",
        fallbackName = "WRIT VOUCHERS",
    },
}

local function GetCharacterCurrencyDefinitions()
    local definitions = {}

    for index = 1, #CHARACTER_CURRENCY_DEFINITIONS do
        local source = CHARACTER_CURRENCY_DEFINITIONS[index]
        local currencyType = _G[source.constantName]

        if currencyType ~= nil then
            definitions[#definitions + 1] = {
                currencyType = currencyType,
                fallbackName = source.fallbackName,
            }
        end
    end

    return definitions
end

local function ReadCurrencyAmount(
    currencyType,
    currencyLocation
)
    if type(GetCurrencyAmount) ~= "function"
        or currencyType == nil
        or currencyLocation == nil
    then
        return nil
    end

    local ok, amount = pcall(
        GetCurrencyAmount,
        currencyType,
        currencyLocation
    )

    if ok and type(amount) == "number" then
        return amount
    end

    return nil
end

local function ReadBankCurrencyAmount(currencyType)
    local amount = ReadCurrencyAmount(
        currencyType,
        CURRENCY_LOCATION_BANK
    )

    if amount ~= nil then
        return amount
    end

    if type(GetBankedCurrencyAmount) == "function" then
        local ok, bankedAmount = pcall(
            GetBankedCurrencyAmount,
            currencyType
        )

        if ok and type(bankedAmount) == "number" then
            return bankedAmount
        end
    end

    if CURT_MONEY
        and currencyType == CURT_MONEY
        and type(GetBankedMoney) == "function"
    then
        local ok, bankedMoney = pcall(GetBankedMoney)

        if ok and type(bankedMoney) == "number" then
            return bankedMoney
        end
    end

    if CURT_TELVAR_STONES
        and currencyType == CURT_TELVAR_STONES
        and type(GetBankedTelvarStones) == "function"
    then
        local ok, bankedTelvar = pcall(
            GetBankedTelvarStones
        )

        if ok and type(bankedTelvar) == "number" then
            return bankedTelvar
        end
    end

    return 0
end

local function ScanCharacterCurrencies()
    local currencies = {}
    local definitions =
        GetCharacterCurrencyDefinitions()

    for index = 1, #definitions do
        local currencyType =
            definitions[index].currencyType
        local amount = ReadCurrencyAmount(
            currencyType,
            CURRENCY_LOCATION_CHARACTER
        )

        currencies[tostring(currencyType)] =
            amount or 0
    end

    return currencies
end

local function ScanBankCurrencies()
    local currencies = {}
    local definitions =
        GetCharacterCurrencyDefinitions()

    for index = 1, #definitions do
        local currencyType =
            definitions[index].currencyType

        currencies[tostring(currencyType)] =
            ReadBankCurrencyAmount(currencyType)
    end

    return currencies
end

local function SetName(itemLink)
    if not GetItemLinkSetInfo then
        return ""
    end

    local hasSet, name = GetItemLinkSetInfo(itemLink, false)
    return hasSet and (name or "") or ""
end

local function IterateBag(bagId, callback)
    if ZO_IterateBagSlots then
        for slotIndex in ZO_IterateBagSlots(bagId) do
            callback(slotIndex)
        end
        return
    end

    local size = GetBagSize and GetBagSize(bagId) or 0
    for slotIndex = 0, size - 1 do
        callback(slotIndex)
    end
end

local function PackFilterTypes(...)
    local packed = {}
    local count = select("#", ...)

    for index = 1, count do
        local value = select(index, ...)

        if value ~= nil
            and value ~= 0
            and not ZO_IsElementInNumericallyIndexedTable(
                packed,
                value
            )
        then
            packed[#packed + 1] = value
        end
    end

    return packed
end

local function GetFilterData(itemLink, bagId, slotIndex)
    if itemLink
        and itemLink ~= ""
        and GetItemLinkFilterTypeInfo
    then
        local filterData = PackFilterTypes(
            GetItemLinkFilterTypeInfo(itemLink)
        )

        if #filterData > 0 then
            return filterData
        end
    end

    if bagId ~= nil
        and slotIndex ~= nil
        and GetItemFilterTypeInfo
    then
        return PackFilterTypes(
            GetItemFilterTypeInfo(bagId, slotIndex)
        )
    end

    return {}
end

local function GetLinkDisplayQuality(
    itemLink,
    savedQuality
)
    if itemLink and itemLink ~= "" then
        if GetItemLinkDisplayQuality then
            local quality =
                GetItemLinkDisplayQuality(itemLink)

            if quality ~= nil then
                return quality
            end
        end

        if GetItemLinkQuality then
            local quality =
                GetItemLinkQuality(itemLink)

            if quality ~= nil then
                return quality
            end
        end
    end

    return savedQuality
        or ITEM_DISPLAY_QUALITY_NORMAL
end

-- Snapshots are deliberately minimal: an item link plus a stack count.
-- Everything shown in All Inventories (name, icon, quality, type, filter
-- data, set name) is derived from the link when the index is built, so the
-- SavedVariables file and the resident Lua tables stay small. Console
-- add-ons share a ~100 MB Lua budget; the previous 11-field snapshot was
-- roughly 1 KB per item and was parsed back in at every loading screen.
local function ReadItem(bagId, slotIndex)
    local count = GetSlotStackSize(bagId, slotIndex) or 0
    if count <= 0 then
        return nil
    end

    local itemLink = GetItemLink(
        bagId,
        slotIndex,
        LINK_STYLE_DEFAULT
    ) or ""

    if itemLink == "" then
        return nil
    end

    return {
        itemLink = itemLink,
        count = count,
    }
end

-- Rewrites a snapshot list from an older BCO version down to the minimal
-- schema in place. Runs once per list at load so the next SavedVariables
-- write shrinks the file. Entries without an item link cannot be resolved
-- and are dropped.
local function SlimSnapshotList(items)
    if type(items) ~= "table" then
        return {}
    end

    local write = 1

    for read = 1, #items do
        local snapshot = items[read]
        local itemLink = type(snapshot) == "table"
            and snapshot.itemLink
            or nil

        if type(itemLink) == "string" and itemLink ~= "" then
            local count = tonumber(snapshot.count) or 1

            -- Only allocate a replacement when the entry still carries the
            -- old derived fields; already-slim entries are kept as-is.
            if snapshot.name ~= nil
                or snapshot.itemId ~= nil
                or snapshot.filterData ~= nil
                or snapshot.count ~= count
            then
                snapshot = {
                    itemLink = itemLink,
                    count = count,
                }
            end

            items[write] = snapshot
            write = write + 1
        end
    end

    for index = write, #items do
        items[index] = nil
    end

    return items
end

local function ScanBag(bagId)
    local items = {}

    IterateBag(bagId, function(slotIndex)
        local item = ReadItem(bagId, slotIndex)
        if item then
            items[#items + 1] = item
        end
    end)

    return items
end

local function Append(target, source)
    for index = 1, #(source or {}) do
        target[#target + 1] = source[index]
    end
end


local HOUSE_BANK_CONSTANT_NAMES = {
    "BAG_HOUSE_BANK_ONE",
    "BAG_HOUSE_BANK_TWO",
    "BAG_HOUSE_BANK_THREE",
    "BAG_HOUSE_BANK_FOUR",
    "BAG_HOUSE_BANK_FIVE",
    "BAG_HOUSE_BANK_SIX",
    "BAG_HOUSE_BANK_SEVEN",
    "BAG_HOUSE_BANK_EIGHT",
    "BAG_HOUSE_BANK_NINE",
    "BAG_HOUSE_BANK_TEN",
}

local HOUSE_BANK_ORDINALS = {}

for index = 1, #HOUSE_BANK_CONSTANT_NAMES do
    local bagId = _G[HOUSE_BANK_CONSTANT_NAMES[index]]

    if bagId ~= nil then
        HOUSE_BANK_ORDINALS[bagId] = index
    end
end

local function IsFurnitureVaultBag(bagId)
    if bagId == nil then
        return false
    end

    if BAG_FURNITURE_VAULT
        and bagId == BAG_FURNITURE_VAULT
    then
        return true
    end

    if type(IsFurnitureVault) == "function" then
        local ok, result = pcall(
            IsFurnitureVault,
            bagId
        )

        if ok then
            return result == true
        end
    end

    return false
end

local function IsHousingStorageBag(bagId)
    if bagId == nil then
        return false
    end

    if IsFurnitureVaultBag(bagId) then
        return true
    end

    if type(IsHouseBankBag) == "function" then
        local ok, result = pcall(
            IsHouseBankBag,
            bagId
        )

        if ok and result == true then
            return true
        end
    end

    return HOUSE_BANK_ORDINALS[bagId] ~= nil
end

local function TryGetStorageCollectibleId(
    getCollectibleId,
    bagId
)
    if type(getCollectibleId) ~= "function" then
        return 0
    end

    local ok, collectibleId = pcall(
        getCollectibleId,
        bagId
    )

    if ok
        and collectibleId
        and collectibleId ~= 0
    then
        return collectibleId
    end

    return 0
end

local function GetStorageCollectibleId(bagId)
    local collectibleId =
        TryGetStorageCollectibleId(
            GetCollectibleForBag,
            bagId
        )

    if collectibleId ~= 0 then
        return collectibleId
    end

    return TryGetStorageCollectibleId(
        GetCollectibleForHouseBankBag,
        bagId
    )
end

local function FormatStorageName(name)
    name = Trim(name)

    if name == "" then
        return ""
    end

    if zo_strformat then
        return zo_strformat("<<1>>", name)
    end

    return name
end

local function GetStorageBagName(bagId)
    local collectibleId =
        GetStorageCollectibleId(bagId)

    if collectibleId ~= 0 then
        if type(GetCollectibleNickname) == "function" then
            local ok, nickname = pcall(
                GetCollectibleNickname,
                collectibleId
            )

            nickname = ok
                and FormatStorageName(nickname)
                or ""

            if nickname ~= "" then
                return nickname, collectibleId
            end
        end

        if type(GetCollectibleName) == "function" then
            local ok, collectibleName = pcall(
                GetCollectibleName,
                collectibleId
            )

            collectibleName = ok
                and FormatStorageName(collectibleName)
                or ""

            if collectibleName ~= "" then
                return collectibleName, collectibleId
            end
        end
    end

    if IsFurnitureVaultBag(bagId) then
        return "Furnishing Vault", collectibleId
    end

    local ordinal = HOUSE_BANK_ORDINALS[bagId]

    if ordinal then
        return string.format(
            "Housing Storage %d",
            ordinal
        ), collectibleId
    end

    return "Housing Storage", collectibleId
end

function BCO:ScanBank()
    local items = ScanBag(BAG_BANK)

    if BAG_SUBSCRIBER_BANK then
        Append(items, ScanBag(BAG_SUBSCRIBER_BANK))
    end

    self.savedVars.shared.bank = {
        items = items,
        updated = Now(),
    }
end

function BCO:ScanStorageBag(bagId)
    if not IsHousingStorageBag(bagId) then
        return false
    end

    local name, collectibleId =
        GetStorageBagName(bagId)
    local key = tostring(bagId)

    self.savedVars.shared.storage =
        self.savedVars.shared.storage or {}

    self.savedVars.shared.storage[key] = {
        bagId = bagId,
        name = name,
        collectibleId = collectibleId,
        isFurnitureVault =
            IsFurnitureVaultBag(bagId),
        items = ScanBag(bagId),
        updated = Now(),
    }

    return true
end

function BCO:ScanOpenBankLocation()
    if not self.bankOpen then
        return false
    end

    local bagId = self.activeBankBag

    if bagId == nil
        and type(GetBankingBag) == "function"
    then
        local ok, currentBagId = pcall(GetBankingBag)

        if ok then
            bagId = currentBagId
            self.activeBankBag = currentBagId
        end
    end

    if bagId == BAG_BANK then
        self:ScanBank()
        return "bank"
    elseif IsHousingStorageBag(bagId) then
        if self:ScanStorageBag(bagId) then
            return "storage:" .. tostring(bagId)
        end
    end

    return nil
end

-- Snapshot data changed. While All Inventories is on screen the aggregate
-- is rebuilt shortly afterwards so the open list stays current; otherwise
-- the rebuild waits until the next time All Inventories is opened.
function BCO:ScheduleIndexRebuild(delayMs, ...)
    local keyCount = select("#", ...)

    if keyCount == 0 then
        self:MarkIndexDirty()
    else
        for index = 1, keyCount do
            local key = select(index, ...)

            if key then
                self:MarkSourceDirty(key)
                self:NoteHeldSourceChanged(key)
            end
        end
    end

    if not self.active then
        return
    end

    self.indexRebuildGeneration =
        self.indexRebuildGeneration + 1

    local generation = self.indexRebuildGeneration

    zo_callLater(function()
        if generation ~= BCO.indexRebuildGeneration
            or not BCO.active
        then
            return
        end

        -- EnsureIndex either patches the resident aggregate in place
        -- (incremental) and returns true, or starts a chunked rebuild whose
        -- completion callback refreshes the list. Only the former needs the
        -- explicit refresh here.
        if BCO:EnsureIndex() then
            local KEEP_SELECTION = false
            BCO:RefreshActiveBCOList(KEEP_SELECTION)
        end
    end, delayMs or 0)
end

local function GetCurrentOwnedHouseId()
    if type(GetCurrentZoneHouseId) ~= "function" then
        return nil
    end

    local ok, houseId = pcall(GetCurrentZoneHouseId)

    if not ok or not houseId or houseId == 0 then
        return nil
    end

    -- Only catalog houses the account owns. Visited houses would create
    -- misleading locations for items the player cannot retrieve.
    if type(IsOwnerOfCurrentHouse) == "function" then
        local okOwner, isOwner = pcall(IsOwnerOfCurrentHouse)

        if not okOwner or isOwner ~= true then
            return nil
        end
    end

    return houseId
end

-- Uses the standard house name from the collectible, matching how the base
-- game labels houses (e.g. the housing preview UI). Player-set nicknames
-- are intentionally ignored so locations read consistently.
local function GetHouseDisplayName(houseId)
    local collectibleId = 0

    if type(GetCollectibleIdForHouse) == "function" then
        local ok, id = pcall(
            GetCollectibleIdForHouse,
            houseId
        )

        if ok and id then
            collectibleId = id
        end
    end

    if collectibleId ~= 0 then
        if type(GetCollectibleName) == "function" then
            local ok, collectibleName = pcall(
                GetCollectibleName,
                collectibleId
            )

            collectibleName = ok
                and FormatStorageName(collectibleName)
                or ""

            if collectibleName ~= "" then
                return collectibleName
            end
        end
    end

    return string.format("House %d", houseId)
end

-- Builds an item snapshot from a bare item link (no bag slot). Used for
-- placed house furnishings and guild store listings. count starts at 0 and
-- is accumulated by the caller.
local function ReadItemLinkSnapshot(itemLink)
    if not itemLink or itemLink == "" then
        return nil
    end

    return {
        itemLink = itemLink,
        count = 0,
    }
end

-- Walks every furnishing placed in the current owned house in small chunks
-- so large houses (700+ placed items) never stall a frame. Duplicate
-- furnishings collapse into one snapshot entry with a count, which keeps
-- SavedVariables small and the link-derived reads to one per unique item.
function BCO:ScanCurrentHouse()
    local houseId = GetCurrentOwnedHouseId()

    if not houseId
        or type(GetNextPlacedHousingFurnitureId)
            ~= "function"
    then
        return false
    end

    self.houseScanToken = self.houseScanToken + 1
    local token = self.houseScanToken

    local aggregate = {}
    local items = {}
    local furnitureId = nil

    local function ProcessChunk()
        if token ~= BCO.houseScanToken then
            return
        end

        -- Abandon the scan if the player left the house mid-walk; a fresh
        -- scan starts on the next activation inside an owned house.
        if GetCurrentOwnedHouseId() ~= houseId then
            return
        end

        local processed = 0
        local done = false

        while processed < 40 do
            local ok, nextId = pcall(
                GetNextPlacedHousingFurnitureId,
                furnitureId
            )

            if not ok or not nextId then
                done = true
                break
            end

            furnitureId = nextId

            local itemLink = ""

            if type(GetPlacedFurnitureLink) == "function" then
                local okLink, link = pcall(
                    GetPlacedFurnitureLink,
                    furnitureId,
                    LINK_STYLE_DEFAULT
                )

                if okLink then
                    itemLink = link or ""
                end
            end

            -- Collectible-based furnishings return no item link. They are
            -- not inventory items, so they stay out of the item catalog.
            if itemLink ~= "" then
                local snapshot = aggregate[itemLink]

                if not snapshot then
                    snapshot = ReadItemLinkSnapshot(itemLink)

                    if snapshot then
                        aggregate[itemLink] = snapshot
                        items[#items + 1] = snapshot
                    end
                end

                if snapshot then
                    snapshot.count = snapshot.count + 1
                end
            end

            processed = processed + 1
        end

        if not done then
            zo_callLater(ProcessChunk, 0)
            return
        end

        BCO.savedVars.shared.houses =
            BCO.savedVars.shared.houses or {}

        BCO.savedVars.shared.houses[tostring(houseId)] = {
            houseId = houseId,
            name = GetHouseDisplayName(houseId),
            items = items,
            updated = Now(),
        }

        BCO:ScheduleIndexRebuild(
            50,
            "house:" .. tostring(houseId)
        )
    end

    ProcessChunk()
    return true
end

function BCO:ScheduleHouseScan(delayMs)
    if self.houseScanScheduled then
        return
    end

    self.houseScanScheduled = true

    zo_callLater(function()
        BCO.houseScanScheduled = false
        BCO:ScanCurrentHouse()
    end, delayMs or 750)
end

local function GetActiveTradingHouseGuild()
    local guildId, guildName = nil, ""

    if type(GetCurrentTradingHouseGuildDetails)
        == "function"
    then
        local ok, id, name = pcall(
            GetCurrentTradingHouseGuildDetails
        )

        if ok and id and id ~= 0 then
            guildId = id
            guildName = name or ""
        end
    end

    if not guildId
        and type(GetSelectedTradingHouseGuildId)
            == "function"
    then
        local ok, id = pcall(
            GetSelectedTradingHouseGuildId
        )

        if ok and id and id ~= 0 then
            guildId = id
        end
    end

    if not guildId then
        return nil, ""
    end

    guildName = FormatStorageName(guildName)

    if guildName == ""
        and type(GetGuildName) == "function"
    then
        local ok, name = pcall(GetGuildName, guildId)

        if ok then
            guildName = FormatStorageName(name)
        end
    end

    if guildName == "" then
        guildName = string.format(
            "Guild %d",
            guildId
        )
    end

    return guildId, guildName
end

-- A guild store listing lasts 30 days.
local LISTING_SECONDS = 30 * 24 * 60 * 60

-- The mail of a sale is kept 14 days; its id is remembered a day longer.
local SALE_MAIL_SECONDS = 15 * 24 * 60 * 60


-- What the mail of a sale at this price holds: the price less the guild
-- store's cut. The listing fee was paid when the item was listed.
local function SaleMailGold(price)
    if type(price) ~= "number"
        or price <= 0
        or type(GetTradingHousePostPriceInfo) ~= "function"
    then
        return nil
    end

    local ok, _, cut = pcall(GetTradingHousePostPriceInfo, price)

    if ok and type(cut) == "number" then
        return price - cut
    end

    return nil
end

-- The source key the aggregate and the tooltip index give a guild.
local function ListingSourceKey(listingKey, listing)
    return "guild:" .. tostring(
        listing.guildId or tonumber(listingKey) or 0
    )
end

-- A guild's snapshot holds one entry per listing (item link, stack, what
-- its sale mail would hold, when it expires, when it was last known to be
-- listed) and, summed from those, the items list every reader counts.
local function SumListingEntries(listing)
    local aggregate = {}
    local items = {}
    local entries = listing.entries or {}

    for index = 1, #entries do
        local entry = entries[index]
        local snapshot = aggregate[entry.itemLink]

        if not snapshot then
            snapshot = ReadItemLinkSnapshot(entry.itemLink)

            if snapshot then
                aggregate[entry.itemLink] = snapshot
                items[#items + 1] = snapshot
            end
        end

        if snapshot then
            snapshot.count =
                snapshot.count + (tonumber(entry.count) or 1)
        end
    end

    listing.items = items
end

-- False only when the game says the account is no longer in that guild.
local function IsListingGuildJoined(listingKey, listing)
    local guildId = listing.guildId or tonumber(listingKey)

    if not guildId or type(IsPlayerInGuild) ~= "function" then
        return true
    end

    local ok, inGuild = pcall(IsPlayerInGuild, guildId)

    return not (ok and inGuild == false)
end

-- A listing that was in a guild's snapshot and is missing from the game's
-- freshly fetched list, before its time ran out, was sold, and the fetch
-- has already taken it off. Its sale mail, read later, must take nothing
-- more: the record of what that mail holds waits for it here, with the
-- span the sale fell in. Records outlive the mail by a day; at most 60.
local function GoneListings(previous, entries, now, fetched)
    local gone = {}

    if type(previous) ~= "table" then
        return nil
    end

    for index = 1, #(previous.gone or {}) do
        local record = previous.gone[index]

        if type(record) == "table"
            and (tonumber(record.before) or 0)
                > now - SALE_MAIL_SECONDS
        then
            gone[#gone + 1] = record
        end
    end

    -- After a cancel the missing listing is the canceled one: no mail.
    if fetched and type(previous.entries) == "table" then
        local taken = {}

        for index = 1, #previous.entries do
            local old = previous.entries[index]

            if type(old.net) == "number"
                and (
                    type(old.expires) ~= "number"
                    or old.expires > now
                )
            then
                local found = false

                for candidate = 1, #entries do
                    if not taken[candidate]
                        and entries[candidate].net == old.net
                        and entries[candidate].count == old.count
                    then
                        taken[candidate] = true
                        found = true
                        break
                    end
                end

                if not found then
                    gone[#gone + 1] = {
                        net = old.net,
                        after = tonumber(old.seen) or 0,
                        before = now,
                    }
                end
            end
        end
    end

    while #gone > 60 do
        table.remove(gone, 1)
    end

    if #gone == 0 then
        return nil
    end

    return gone
end

-- Snapshots written before 1.17.0 hold the summed items only. Each item
-- becomes one entry that expires 30 days after that snapshot at the
-- latest, so an old snapshot empties by itself. Runs once per snapshot.
function BCO:AdoptListingSnapshots()
    for _, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table"
            and type(listing.entries) ~= "table"
        then
            local seen = tonumber(listing.updated) or 0
            local entries = {}

            for index = 1, #(listing.items or {}) do
                local snapshot = listing.items[index]

                entries[#entries + 1] = {
                    itemLink = snapshot.itemLink,
                    count = tonumber(snapshot.count) or 1,
                    expires = seen + LISTING_SECONDS,
                    seen = seen,
                }
            end

            listing.entries = entries
        end
    end
end

-- Snapshots the player's own sell listings for the guild currently selected
-- at the trading house, from the list the game holds once it has fetched
-- it: after the Listings tab loads and after a listing is canceled. BCO
-- sends no request of its own, since the trading house takes one request
-- at a time and a request on arrival kept Search locked for seconds. A
-- player can hold at most 30 listings per guild, so this scan runs
-- synchronously. An empty result still overwrites the stored snapshot.
-- fetched: the game has just fetched the list (not shortened it by a
-- cancel), so a listing now missing from it was sold.
function BCO:ScanTradingHouseListings(fetched)
    if not self.tradingHouseOpen
        or type(GetNumTradingHouseListings)
            ~= "function"
        or type(GetTradingHouseListingItemLink)
            ~= "function"
    then
        ListingLog(
            "listings not read: trader open %s",
            tostring(self.tradingHouseOpen)
        )
        return false
    end

    local guildId, guildName =
        GetActiveTradingHouseGuild()

    if not guildId then
        ListingLog("listings not read: the trader names no guild")
        return false
    end

    local entries = {}
    local now = Now()
    local okCount, listingCount = pcall(
        GetNumTradingHouseListings
    )

    if not okCount then
        ListingLog(
            "listings not read: %s",
            tostring(listingCount)
        )
        return false
    end

    for index = 1, listingCount or 0 do
        local okLink, itemLink = pcall(
            GetTradingHouseListingItemLink,
            index,
            LINK_STYLE_DEFAULT
        )

        if okLink and itemLink and itemLink ~= "" then
            local stackCount = 1
            local secondsLeft = LISTING_SECONDS
            local price = nil

            if type(GetTradingHouseListingItemInfo)
                == "function"
            then
                local okInfo, _, _, _, listingStack, _,
                    timeRemaining, salePrice =
                    pcall(
                        GetTradingHouseListingItemInfo,
                        index
                    )

                if okInfo then
                    if type(listingStack) == "number"
                        and listingStack > 0
                    then
                        stackCount = listingStack
                    end

                    if type(timeRemaining) == "number"
                        and timeRemaining > 0
                    then
                        secondsLeft = timeRemaining
                    end

                    price = salePrice
                end
            end

            entries[#entries + 1] = {
                itemLink = itemLink,
                count = stackCount,
                net = SaleMailGold(price),
                expires = now + secondsLeft,
                seen = now,
            }
        end
    end

    self.savedVars.shared.guildListings =
        self.savedVars.shared.guildListings or {}

    local listings =
        self.savedVars.shared.guildListings

    local listing = {
        guildId = guildId,
        name = guildName,
        entries = entries,
        gone = GoneListings(
            listings[tostring(guildId)],
            entries,
            now,
            fetched == true
        ),
        updated = now,
    }

    SumListingEntries(listing)
    listings[tostring(guildId)] = listing

    -- Drop snapshots for guilds the account has since left; their listings
    -- were returned by mail and no longer exist.
    if type(IsPlayerInGuild) == "function" then
        for key, other in pairs(listings) do
            local listedGuildId =
                type(other) == "table"
                and other.guildId
                or tonumber(key)

            if listedGuildId then
                local ok, inGuild = pcall(
                    IsPlayerInGuild,
                    listedGuildId
                )

                if ok and inGuild == false then
                    listings[key] = nil
                end
            end
        end
    end

    ListingLog(
        "read %s (%s): %s of the game's %s listings, %s item(s) counted, %s sold awaiting their mail",
        tostring(guildName),
        tostring(guildId),
        tostring(#entries),
        tostring(listingCount),
        tostring(#listing.items),
        tostring(#(listing.gone or {}))
    )

    if LogOn() then
        for index = 1, #entries do
            ListingLog(
                "  %s x%s",
                tostring(entries[index].itemLink),
                tostring(entries[index].count)
            )
        end
    end

    self:ScheduleIndexRebuild(
        50,
        "guild:" .. tostring(guildId)
    )
    return true
end

function BCO:ScheduleListingScan(fetched)
    if fetched then
        self.listingScanFetched = true
    end

    if self.listingScanScheduled then
        return
    end

    self.listingScanScheduled = true

    zo_callLater(function()
        local wasFetched = BCO.listingScanFetched == true

        BCO.listingScanScheduled = false
        BCO.listingScanFetched = false
        BCO:ScanTradingHouseListings(wasFetched)
    end, 250)
end

-- The game's own call that lists an item is the one place that names the
-- item, the stack and the price together, so it is read on its way
-- through. The hook reads only and always lets the game's call run.
-- The game has just asked the trading house to list an item: what was
-- listed is read from the bag slot, which still holds it until the trading
-- house answers. Hooked the secure way, after the game's own function has
-- run (ARCHITECTURE.md, rule 1).
function BCO:InstallListingPostHook()
    if self.listingPostHookInstalled then
        return true
    end

    if type(SecurePostHook) ~= "function"
        or type(IsPrivateFunction) ~= "function"
        or IsPrivateFunction("RequestPostItemOnTradingHouse")
        or type(IsProtectedFunction) == "function"
            and IsProtectedFunction("RequestPostItemOnTradingHouse")
        or type(RequestPostItemOnTradingHouse) ~= "function"
    then
        ListingLog(
            "listing hook not placed: SecurePostHook is a %s, IsPrivateFunction a %s, private %s, protected %s",
            type(SecurePostHook),
            type(IsPrivateFunction),
            tostring(
                type(IsPrivateFunction) == "function"
                    and IsPrivateFunction("RequestPostItemOnTradingHouse")
            ),
            tostring(
                type(IsProtectedFunction) == "function"
                    and IsProtectedFunction("RequestPostItemOnTradingHouse")
            )
        )
        return false
    end

    SecurePostHook(
        _G,
        "RequestPostItemOnTradingHouse",
        function(bagId, slotIndex, quantity, price)
            local ok, failure = pcall(function()
                BCO.pendingPost = {
                    itemLink = GetItemLink(
                        bagId,
                        slotIndex,
                        LINK_STYLE_DEFAULT
                    ),
                    count = quantity,
                    price = price,
                }
            end)

            ListingLog(
                "listing asked for: bag %s slot %s x%s at %s, the slot's link %s%s",
                tostring(bagId),
                tostring(slotIndex),
                tostring(quantity),
                tostring(price),
                tostring(BCO.pendingPost and BCO.pendingPost.itemLink),
                ok and "" or (", failed: " .. tostring(failure))
            )
        end
    )

    self.listingPostHookInstalled = true
    ListingLog("listing hook placed")
    return true
end

function BCO:CountPostedListing(posted)
    if type(posted) ~= "table"
        or type(posted.itemLink) ~= "string"
        or posted.itemLink == ""
    then
        ListingLog(
            "a listing went through and is not counted: %s",
            type(posted) ~= "table"
                and "the listing hook saw no request for it"
                or ("the slot gave the link '"
                    .. tostring(posted.itemLink) .. "'")
        )
        return false
    end

    local guildId, guildName =
        GetActiveTradingHouseGuild()

    if not guildId then
        ListingLog(
            "a listing went through and is not counted: the trader names no guild"
        )
        return false
    end

    self.savedVars.shared.guildListings =
        self.savedVars.shared.guildListings or {}

    local listings =
        self.savedVars.shared.guildListings
    local listingKey = tostring(guildId)
    local listing = listings[listingKey]
    local now = Now()

    if type(listing) ~= "table" then
        listing = {
            guildId = guildId,
            name = guildName,
            entries = {},
            updated = now,
        }
        listings[listingKey] = listing
    end

    listing.entries = listing.entries or {}
    listing.entries[#listing.entries + 1] = {
        itemLink = posted.itemLink,
        count = tonumber(posted.count) or 1,
        net = SaleMailGold(posted.price),
        expires = now + LISTING_SECONDS,
        seen = now,
    }

    SumListingEntries(listing)

    ListingLog(
        "listed %s x%s at %s in %s",
        posted.itemLink,
        tostring(posted.count),
        tostring(posted.price),
        tostring(guildName)
    )

    self:ScheduleIndexRebuild(
        50,
        ListingSourceKey(listingKey, listing)
    )
    return true
end

-- Listings past their 30 days come off; the game mails the item back.
function BCO:DropExpiredListings()
    local now = Now()

    if now <= 0 then
        return
    end

    for listingKey, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table"
            and type(listing.entries) == "table"
        then
            local kept = {}

            for index = 1, #listing.entries do
                local entry = listing.entries[index]

                if type(entry.expires) ~= "number"
                    or entry.expires > now
                then
                    kept[#kept + 1] = entry
                end
            end

            if #kept < #listing.entries then
                ListingLog(
                    "%s listings expired in %s",
                    tostring(#listing.entries - #kept),
                    tostring(listing.name)
                )

                listing.entries = kept
                SumListingEntries(listing)
                self:ScheduleIndexRebuild(
                    50,
                    ListingSourceKey(listingKey, listing)
                )
            end
        end
    end
end

-- The mail of a sale names neither the item nor the guild, only the gold.
-- The listing it pays for is the one whose price less the store's cut is
-- that gold, among the listings known before the mail was sent. Several
-- listings at one price are told apart only at the next scan of their
-- guild; until then the one nearest its expiry comes off, which keeps the
-- total right.
function BCO:FindSoldListing(gold, soldAt)
    local foundKey, foundListing, foundIndex = nil, nil, nil
    local foundOff, foundExpires = nil, nil

    for listingKey, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table"
            and type(listing.entries) == "table"
            and IsListingGuildJoined(listingKey, listing)
        then
            for index = 1, #listing.entries do
                local entry = listing.entries[index]

                if type(entry.net) == "number"
                    and (entry.seen or 0) <= soldAt + 5
                    and (entry.expires or soldAt + 1) > soldAt
                then
                    -- A gold piece of rounding either way is allowed
                    -- for; an exact amount wins.
                    local off = math.abs(entry.net - gold)
                    local expires = entry.expires or 0

                    if off <= 1
                        and (
                            not foundOff
                            or off < foundOff
                            or off == foundOff
                                and expires < foundExpires
                        )
                    then
                        foundKey, foundListing, foundIndex =
                            listingKey, listing, index
                        foundOff, foundExpires = off, expires
                    end
                end
            end
        end
    end

    return foundKey, foundListing, foundIndex
end

-- A sale that a fetch of its guild's listings already took off (see
-- GoneListings): the mail uses up that record and takes nothing more.
function BCO:TakeGoneListing(gold, soldAt)
    local foundListing, foundIndex, foundOff = nil, nil, nil

    for _, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table"
            and type(listing.gone) == "table"
        then
            for index = 1, #listing.gone do
                local record = listing.gone[index]

                if type(record) == "table"
                    and type(record.net) == "number"
                    and soldAt >= (tonumber(record.after) or 0) - 5
                    and soldAt <= (tonumber(record.before) or 0) + 5
                then
                    local off = math.abs(record.net - gold)

                    if off <= 1
                        and (not foundOff or off < foundOff)
                    then
                        foundListing, foundIndex, foundOff =
                            listing, index, off
                    end
                end
            end
        end
    end

    if not foundListing then
        return false
    end

    table.remove(foundListing.gone, foundIndex)

    if #foundListing.gone == 0 then
        foundListing.gone = nil
    end

    ListingLog(
        "mail of %s gold: a sale in %s its Listings had already shown",
        tostring(gold),
        tostring(foundListing.name)
    )
    return true
end

function BCO:CountSale(gold, soldAt)
    if self:TakeGoneListing(gold, soldAt) then
        return true
    end

    local listingKey, listing, index =
        self:FindSoldListing(gold, soldAt)

    if not listing then
        ListingLog(
            "mail of %s gold sent at %s pays for no known listing",
            tostring(gold),
            tostring(soldAt)
        )
        return false
    end

    local entry = table.remove(listing.entries, index)

    SumListingEntries(listing)

    ListingLog(
        "mail of %s gold: sold %s x%s from %s",
        tostring(gold),
        tostring(entry.itemLink),
        tostring(entry.count),
        tostring(listing.name)
    )

    self:ScheduleIndexRebuild(
        50,
        ListingSourceKey(listingKey, listing)
    )
    return true
end

-- Reads the inbox the game has just loaded for mail that pays for a sale:
-- system mail holding gold and no item. Each mail is counted once: its id
-- is kept in SavedVariables for as long as the mail is in the inbox, and
-- until it is older than any sale mail gets.
function BCO:ReadSaleMail()
    if type(GetNextMailId) ~= "function"
        or type(GetMailItemInfo) ~= "function"
        or type(Id64ToString) ~= "function"
    then
        return
    end

    self:DropExpiredListings()

    local shared = self.savedVars.shared
    local now = Now()

    shared.saleMail = shared.saleMail or {}

    local counted = shared.saleMail
    local present = {}

    -- Mail already looked at this session, a sale or not.
    self.mailRead = self.mailRead or {}

    local read = self.mailRead
    local walked = 0
    local okNext, mailId = pcall(GetNextMailId, nil)

    while okNext and mailId and walked < 1000 do
        walked = walked + 1

        local okKey, key = pcall(Id64ToString, mailId)

        if okKey and key then
            present[key] = true
        end

        if okKey and key and not read[key] then
            read[key] = true

            if not counted[key] then
                local okInfo, _, _, _, _, _, fromSystem,
                    fromCustomerService, returned,
                    numAttachments, attachedMoney, codAmount,
                    _, secsSinceReceived =
                    pcall(GetMailItemInfo, mailId)

                if okInfo
                    and fromSystem == true
                    and fromCustomerService ~= true
                    and returned ~= true
                    and (numAttachments or 0) == 0
                    and (attachedMoney or 0) > 0
                    and (codAmount or 0) == 0
                then
                    local soldAt =
                        now - (secsSinceReceived or 0)

                    counted[key] = soldAt
                    self:CountSale(attachedMoney, soldAt)
                end
            end
        end

        okNext, mailId = pcall(GetNextMailId, mailId)
    end

    -- Only a walk that reached the end of the inbox says a mail is gone.
    if okNext and not mailId then
        for key, soldAt in pairs(counted) do
            if not present[key]
                and now - (tonumber(soldAt) or 0)
                    > SALE_MAIL_SECONDS
            then
                counted[key] = nil
            end
        end
    end
end

function BCO:ScheduleSaleMailRead()
    if self.saleMailReadScheduled then
        return
    end

    self.saleMailReadScheduled = true

    zo_callLater(function()
        BCO.saleMailReadScheduled = false
        BCO:ReadSaleMail()
    end, 500)
end

function BCO:ScanSharedCurrencies()
    self.savedVars.shared =
        self.savedVars.shared or {}

    self.savedVars.shared.currencies = {
        bank = ScanBankCurrencies(),
        updated = Now(),
    }
end

function BCO:ScanCurrentCurrencies()
    local id = CharacterId()

    if not id then
        return false
    end

    local character =
        self.savedVars.characters[id]

    if type(character) ~= "table" then
        character = {
            id = id,
            name = CharacterName(),
            backpack = {},
            worn = {},
            updated = 0,
        }

        self.savedVars.characters[id] =
            character
    end

    character.id = id
    character.name = CharacterName()
    character.currencies =
        ScanCharacterCurrencies()
    character.currencyUpdated = Now()

    self:ScanSharedCurrencies()
    return true
end

function BCO:ScanCurrentCharacter(rebuildIndex)
    local id = CharacterId()
    if not id then
        return false
    end

    Count("character scans")

    local updated = Now()

    self.savedVars.characters[id] = {
        id = id,
        name = CharacterName(),
        backpack = ScanBag(BAG_BACKPACK),
        worn = ScanBag(BAG_WORN),
        currencies = ScanCharacterCurrencies(),
        currencyUpdated = updated,
        updated = updated,
    }

    self:ScanSharedCurrencies()

    local bankSourceKey = nil

    if self.bankOpen then
        bankSourceKey = self:ScanOpenBankLocation()
    end

    if rebuildIndex ~= false then
        self:ScheduleIndexRebuild(
            50,
            "char:" .. id .. ":backpack",
            "char:" .. id .. ":worn",
            bankSourceKey
        )
    end

    return true
end

function BCO:ScheduleScan(delayMs)
    if self.scanPending then
        return
    end

    self.scanPending = true

    zo_callLater(function()
        BCO.scanPending = false
        BCO:ScanCurrentCharacter()
    end, delayMs or 350)
end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.GetCharacterCurrencyDefinitions = GetCharacterCurrencyDefinitions
I.GetFilterData = GetFilterData
I.GetHouseDisplayName = GetHouseDisplayName
I.GetLinkDisplayQuality = GetLinkDisplayQuality
I.HOUSE_BANK_ORDINALS = HOUSE_BANK_ORDINALS
I.IsFurnitureVaultBag = IsFurnitureVaultBag
I.SetName = SetName
I.SlimSnapshotList = SlimSnapshotList
