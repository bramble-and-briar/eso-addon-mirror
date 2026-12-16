-- BetterCharacterOverviewMain.lua: events and start-up.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local ListingLog = I.ListingLog
local RegisterCommands = I.RegisterCommands
local SlimSnapshotList = I.SlimSnapshotList
-- @imports end

local function OnCurrencyUpdate()
    BCO:ScanCurrentCurrencies()

    if BCO.active
        and BCO.screen
        and BCO.screen:GetCurrentList()
            == BCO.categoryList
    then
        local selectedData =
            BCO.categoryList:GetTargetData()

        if selectedData
            and selectedData.bcoKey == "currencies"
        then
            BCO:ScheduleCurrencyTooltip(
                selectedData
            )
        end
    end
end

local function OnInventoryUpdate(_, bagId)
    local openBankBag = BCO.activeBankBag
    local isOpenBankUpdate = false

    if BCO.bankOpen then
        if openBankBag == BAG_BANK then
            isOpenBankUpdate = bagId == BAG_BANK
                or bagId == BAG_SUBSCRIBER_BANK
        elseif openBankBag ~= nil then
            isOpenBankUpdate = bagId == openBankBag
        end
    end

    if bagId == BAG_BACKPACK
        or bagId == BAG_WORN
        or isOpenBankUpdate
    then
        BCO:ScheduleScan()
    end
end

local function OnBankOpen(_, bankBag)
    BCO.bankOpen = true
    BCO.activeBankBag = bankBag

    if BCO.activeBankBag == nil
        and type(GetBankingBag) == "function"
    then
        local ok, currentBagId = pcall(GetBankingBag)

        if ok then
            BCO.activeBankBag = currentBagId
        end
    end

    local expectedBag = BCO.activeBankBag

    zo_callLater(function()
        if BCO.bankOpen
            and BCO.activeBankBag == expectedBag
        then
            BCO:ScanCurrentCharacter()
        end
    end, 350)
end

local function OnBankClose()
    BCO.bankOpen = false
    BCO.activeBankBag = nil
end

local function OnPlayerActivated()

    -- One scan after the inventory has settled on slower console loads.
    -- EVENT_PLAYER_ACTIVATED also fires on every zone change, and the
    -- snapshot only needs two API calls per slot, so a single pass is
    -- enough; any later change is caught by the inventory update events.
    -- Goes through ScheduleScan so the EVENT_INVENTORY_FULL_UPDATE that
    -- accompanies every load screen does not add a second full bag walk.
    BCO:ScheduleScan(1000)

    -- No-op outside an owned house. Delayed so placed furniture has loaded
    -- and the character scans above have already run.
    BCO:ScheduleHouseScan(2500)

    -- Listings whose 30 days ran out since the last load screen.
    BCO:DropExpiredListings()

    -- The index behind the tooltip counts; built once per session.
    BCO:ScheduleHeldBuild()
end

local function OnHouseFurnitureChanged()
    BCO:ScheduleHouseScan()
end

-- Opening a trader sends nothing: the listings are read when the game
-- fetches them itself (the Listings tab), so Search is free on arrival.
local function OnTradingHouseOpened()
    BCO.tradingHouseOpen = true
    BCO.pendingPost = nil

    local placed = BCO:InstallListingPostHook()

    ListingLog(
        "trader opened: listing hook %s",
        placed and "in place" or "NOT in place"
    )
end

local function OnTradingHouseClosed()
    BCO.tradingHouseOpen = false
    BCO.pendingPost = nil
end

local function OnTradingHouseResponse(
    _,
    responseType,
    result
)
    local succeeded = result == TRADING_HOUSE_RESULT_SUCCESS

    -- Searches answer here too, a page at a time; only the three kinds
    -- BCO acts on get a line.
    if responseType == TRADING_HOUSE_RESULT_POST_PENDING
        or responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING
        or responseType == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING
    then
        ListingLog(
            "trader answered: %s, result %s (%s); a listing request seen: %s",
            responseType == TRADING_HOUSE_RESULT_POST_PENDING
                and "item listed"
                or responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING
                    and "listings fetched"
                or "listing canceled",
            tostring(result),
            succeeded and "success" or "refused",
            BCO.pendingPost and "yes" or "no"
        )
    end

    if responseType == TRADING_HOUSE_RESULT_POST_PENDING then
        local posted = BCO.pendingPost

        BCO.pendingPost = nil

        if succeeded then
            BCO:CountPostedListing(posted)
        end
    elseif succeeded
        and (
            responseType
                == TRADING_HOUSE_RESULT_LISTINGS_PENDING
            or responseType
                == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING
        )
    then
        -- The game's own list is current at both moments: just fetched,
        -- or just shortened by the canceled listing.
        BCO:ScheduleListingScan(
            responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING
        )
    end
end

local function OnMailInboxUpdate()
    BCO:ScheduleSaleMailRead()
end

local function OnPlayerDeactivated()
    -- SavedVariables are written as the character unloads. Capture the
    -- current bags synchronously so the next character can see them.
    BCO.scanPending = false
    BCO:ScanCurrentCharacter(false)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= BCO.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(
        BCO.name,
        EVENT_ADD_ON_LOADED
    )

    BCO.savedVars = ZO_SavedVars:NewAccountWide(
        "BetterCharacterOverviewSavedVariables",
        BCO.savedVarVersion,
        nil,
        BCO.defaults
    )

    -- The debug log stays on across UI loads once /bcolog switched it on,
    -- and while on it is costly: a line a tooltip, the whole state at every
    -- load, and every line saved with the logger's buffer. The probes of
    -- 2.1.1 to 2.3.1 asked for it on; this version switches it off once,
    -- and /bcolog on turns it on again as before.
    do
        local settings = BCO.savedVars.settings

        if settings.logSwitchedOffAt ~= 20303 then
            settings.logSwitchedOffAt = 20303
            settings.listingLog = false
        end
    end

    -- All Inventories intentionally excludes the account-wide Craft Bag.
    -- Remove any snapshot left by an older version so it is not retained in
    -- SavedVariables or accidentally reintroduced into the combined index.
    BCO.savedVars.shared = BCO.savedVars.shared or {}
    BCO.savedVars.shared.bank = BCO.savedVars.shared.bank or {
        items = {},
        updated = 0,
    }
    BCO.savedVars.shared.storage =
        BCO.savedVars.shared.storage or {}
    BCO.savedVars.shared.houses =
        BCO.savedVars.shared.houses or {}
    BCO.savedVars.shared.guildListings =
        BCO.savedVars.shared.guildListings or {}
    BCO.savedVars.shared.currencies =
        BCO.savedVars.shared.currencies or {
            bank = {},
            updated = 0,
        }
    BCO.savedVars.shared.currencies.bank =
        BCO.savedVars.shared.currencies.bank or {}
    BCO.savedVars.shared.craftBag = nil

    -- Shrink snapshots written by earlier versions down to the minimal
    -- {itemLink, count} schema (see ReadItem). This frees the derived
    -- fields immediately and makes the next SavedVariables write smaller.
    for _, character in pairs(BCO.savedVars.characters) do
        if type(character) == "table" then
            character.backpack =
                SlimSnapshotList(character.backpack)
            character.worn = SlimSnapshotList(character.worn)
        end
    end

    BCO.savedVars.shared.bank.items =
        SlimSnapshotList(BCO.savedVars.shared.bank.items)

    for _, group in ipairs({
        BCO.savedVars.shared.storage,
        BCO.savedVars.shared.houses,
        BCO.savedVars.shared.guildListings,
    }) do
        for _, source in pairs(group) do
            if type(source) == "table" then
                source.items = SlimSnapshotList(source.items)
            end
        end
    end

    BCO:AdoptListingSnapshots()

    RegisterCommands()

    BCO:InstallHeldTooltipHook()
    BCO:InstallEntry()

    EVENT_MANAGER:RegisterForEvent(
        BCO.name,
        EVENT_PLAYER_ACTIVATED,
        OnPlayerActivated
    )


    EVENT_MANAGER:RegisterForEvent(
        BCO.name,
        EVENT_PLAYER_DEACTIVATED,
        OnPlayerDeactivated
    )

    EVENT_MANAGER:RegisterForEvent(
        BCO.name,
        EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        OnInventoryUpdate
    )

    if EVENT_CURRENCY_UPDATE then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_CURRENCY_UPDATE,
            OnCurrencyUpdate
        )
    end

    if EVENT_CURRENCY_CAPS_CHANGED then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_CURRENCY_CAPS_CHANGED,
            OnCurrencyUpdate
        )
    end

    EVENT_MANAGER:RegisterForEvent(
        BCO.name,
        EVENT_INVENTORY_FULL_UPDATE,
        function()
            BCO:ScheduleScan()
        end
    )

    if EVENT_OPEN_BANK then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_OPEN_BANK,
            OnBankOpen
        )
    end

    if EVENT_CLOSE_BANK then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_CLOSE_BANK,
            OnBankClose
        )
    end

    if EVENT_HOUSING_FURNITURE_PLACED then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_HOUSING_FURNITURE_PLACED,
            OnHouseFurnitureChanged
        )
    end

    if EVENT_HOUSING_FURNITURE_REMOVED then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_HOUSING_FURNITURE_REMOVED,
            OnHouseFurnitureChanged
        )
    end

    if EVENT_OPEN_TRADING_HOUSE then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_OPEN_TRADING_HOUSE,
            OnTradingHouseOpened
        )
    end

    if EVENT_CLOSE_TRADING_HOUSE then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_CLOSE_TRADING_HOUSE,
            OnTradingHouseClosed
        )
    end

    if EVENT_TRADING_HOUSE_RESPONSE_RECEIVED then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_TRADING_HOUSE_RESPONSE_RECEIVED,
            OnTradingHouseResponse
        )
    end

    if EVENT_MAIL_INBOX_UPDATE then
        EVENT_MANAGER:RegisterForEvent(
            BCO.name,
            EVENT_MAIL_INBOX_UPDATE,
            OnMailInboxUpdate
        )
    end
end

EVENT_MANAGER:RegisterForEvent(
    BCO.name,
    EVENT_ADD_ON_LOADED,
    OnAddOnLoaded
)
