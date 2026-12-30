-- Reads what you own: bags, bank, guild banks, craft bag, storage, furniture and currencies.

local FIL = FurysInventoryLedger
-- LibAsync (a required library) runs every piece of work nobody is waiting on, in very small steps, as
-- many each frame as this computer's frame time has room for.
local async = LibAsync
local I = FIL.inner
local ACCOUNT_OWNER, FormatName, NewContainer, Drop, Seal = I.ACCOUNT_OWNER, I.FormatName, I.NewContainer, I.Drop, I.Seal
local SameContents, Store, AddItem, BagStep, CollectibleLabel = I.SameContents, I.Store, I.AddItem, I.BagStep, I.CollectibleLabel

-- A reading is a list of steps. A step is a function that does one small thing (reads one bag slot or
-- one furniture piece, puts one finished container in place) and answers true once it has nothing left
-- to do.
local function RunAll(steps)
    for _, step in ipairs(steps) do
        while not step() do end
    end
end

-- Scanners
local function CharSteps(steps)
    local name = I.charRec.name
    local bag = NewContainer(name, "Character", "Backpack")
    steps[#steps + 1] = BagStep(bag, BAG_BACKPACK, {})
    steps[#steps + 1] = function()
        bag.size, bag.used = GetBagSize(BAG_BACKPACK), GetNumBagUsedSlots(BAG_BACKPACK)
        Store(I.charRec.containers, "backpack", bag)
        return true
    end

    local worn = NewContainer(name, "Character", "Equipped")
    steps[#steps + 1] = BagStep(worn, BAG_WORN, {})
    steps[#steps + 1] = function()
        Store(I.charRec.containers, "worn", worn)
        return true
    end

    if HasActiveCompanion() then
        local defId = GetActiveCompanionDefId()
        local compName = zo_strformat("<<1>>", GetCompanionName(defId))
        -- A companion's gear is the same on every character of the account, so it is kept once per
        -- account (it was kept once per character that had the companion out, and one ring counted
        -- once for each of them).
        local comp = NewContainer(ACCOUNT_OWNER, "Companion", compName .. " (equipped)")
        steps[#steps + 1] = BagStep(comp, BAG_COMPANION_WORN, {})
        steps[#steps + 1] = function()
            Store(I.acct.shared, "companion_" .. defId, comp)
            return true
        end
    end
    return steps
end

local function ScanCharacterBags() RunAll(CharSteps({})) end

local function BankSteps(steps)
    local c = NewContainer(ACCOUNT_OWNER, "Bank", "Bank")
    local index = {}
    steps[#steps + 1] = BagStep(c, BAG_BANK, index)
    steps[#steps + 1] = BagStep(c, BAG_SUBSCRIBER_BANK, index)
    steps[#steps + 1] = function()
        c.size = GetBagUseableSize(BAG_BANK) + GetBagUseableSize(BAG_SUBSCRIBER_BANK)
        c.used = GetNumBagUsedSlots(BAG_BANK) + GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK)
        Store(I.acct.shared, "bank", c)
        return true
    end
    return steps
end

local function ScanBank() RunAll(BankSteps({})) end

-- Guild banks (opt-in, Inventory Toolset settings > Inventory window). Read when you open one, kept in
-- acct.guild by guild id, apart from what you own: the summary, Find, tooltips and the Excel file
-- never see them, only the inventory window does.
local guildTask = async:Create(FIL.name .. "GuildBankRead")
local function StopGuildRead() guildTask:Cancel() end

-- Puts a freshly read guild bank in place.
local function StoreGuildBank(guildId, c)
    -- Same rule as house storage: never replace a saved copy with an empty read (not loaded yet).
    if #c.items == 0 then return end
    c.guildId = guildId
    Seal(c)
    local world = GetWorldName()
    for key, a in pairs(I.SV.accounts) do
        if a ~= I.acct and a.guild and key:find("(" .. world .. ")", 1, true) then
            Drop(a.guild[guildId])
            a.guild[guildId] = nil
        end
    end
    I.acct.guild = I.acct.guild or {}
    -- The same things as last time: nothing changed, nothing to build again
    local old = I.acct.guild[guildId]
    if SameContents(old, c) then
        old.updated = c.updated
        Drop(c)
        return
    end
    Drop(old)
    I.acct.guild[guildId] = c
    FIL.dataRev = FIL.dataRev + 1
    -- The inventory window follows in steps, not in this same frame
    FIL.QueueBrowserRefresh()
end

-- Guild banks of guilds you left are kept for a number of days (slider, 30 recommended), then removed
-- so old banks never slow the addon. The first login a guild is missing marks the bank with the time;
-- a guild that shows up again clears the mark.
local LEFT_GUILD_DAYS = 30
function FIL.LeftGuildDays() return I.SV.settings.leftGuildDays or LEFT_GUILD_DAYS end
local function PruneLeftGuilds()
    if not I.acct.guild or next(I.acct.guild) == nil then return end
    local member = {}
    for i = 1, GetNumGuilds() do member[GetGuildId(i)] = true end
    local now, keep = GetTimeStamp(), FIL.LeftGuildDays() * 86400
    local removed = false
    for guildId, c in pairs(I.acct.guild) do
        if member[guildId] then
            c.leftAt = nil
        elseif not c.leftAt then
            c.leftAt = now
        elseif now - c.leftAt >= keep then
            Drop(c)
            I.acct.guild[guildId] = nil
            removed = true
        end
    end
    if removed then
        FIL.dataRev = FIL.dataRev + 1
        FIL.QueueBrowserRefresh()
    end
end

local function ScanGuildBank()
    StopGuildRead()
    local guildId = GetSelectedGuildBankId()
    if not guildId or guildId == 0 then return end
    local c = NewContainer(ACCOUNT_OWNER, "Guild Bank", zo_strformat("<<1>>", GetGuildName(guildId)))
    local index = {}
    local last
    guildTask:Call(function()
        last = GetNextGuildBankSlotId(last)
        if not last then
            StoreGuildBank(guildId, c)
            return false
        end
        local link = GetItemLink(BAG_GUILDBANK, last, LINK_STYLE_DEFAULT)
        -- Only the stack size. GetSlotStackSize also answers the largest stack, which landed in
        -- AddItem's "bound" place: every guild bank item was marked bound and the bank could not be
        -- packed.
        if link ~= "" then AddItem(c, index, link, (GetSlotStackSize(BAG_GUILDBANK, last))) end
        return true   -- LibAsync calls this again for the next slot
    end)
end

local GUILD_BANK_EVENTS = { EVENT_GUILD_BANK_ITEM_ADDED, EVENT_GUILD_BANK_ITEM_REMOVED, EVENT_GUILD_BANK_UPDATED_QUANTITY }
local GUILD_BANK_NAME = FIL.name .. "GuildBank"
-- True once the game says this guild's bank has loaded (EVENT_GUILD_BANK_ITEMS_READY), false again
-- when the bank opens or another guild is picked. Nothing is read before that; the game's own bank
-- window waits for the same sign.
local guildBankReady = false

-- Items moving in and out while it is open: one read a second after the last change (was half a
-- second, a run of deposits or withdrawals is read once, at its end).
local function OnGuildBankChanged()
    EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
    StopGuildRead()   -- a reading under way is dropped; it starts over two seconds later
    if not guildBankReady then return end
    -- Two seconds after the last change (it was one)
    EVENT_MANAGER:RegisterForUpdate(GUILD_BANK_NAME, 2000, function()
        EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
        if guildBankReady then ScanGuildBank() end
    end)
end

local function OnGuildBankReady()
    guildBankReady = true
    OnGuildBankChanged()
end

-- Another guild picked in the open bank: its items load next, so wait for the sign again.
local function OnGuildBankLoading()
    guildBankReady = false
    EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
    StopGuildRead()
end

local function OnOpenGuildBank()
    guildBankReady = false
    for _, event in ipairs(GUILD_BANK_EVENTS) do
        EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME, event, OnGuildBankChanged)
    end
    EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME, EVENT_GUILD_BANK_ITEMS_READY, OnGuildBankReady)
    EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME, EVENT_GUILD_BANK_SELECTED, OnGuildBankLoading)
end

local function OnCloseGuildBank()
    guildBankReady = false
    for _, event in ipairs(GUILD_BANK_EVENTS) do EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME, event) end
    EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME, EVENT_GUILD_BANK_ITEMS_READY)
    EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME, EVENT_GUILD_BANK_SELECTED)
    EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
    StopGuildRead()
end

-- Off means off: nothing is listened to until the switch is turned on.
local function ApplyGuildBanks()
    if I.SV.settings.guildBanks then
        EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME .. "Open", EVENT_OPEN_GUILD_BANK, OnOpenGuildBank)
        EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME .. "Close", EVENT_CLOSE_GUILD_BANK, OnCloseGuildBank)
    else
        EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME .. "Open", EVENT_OPEN_GUILD_BANK)
        EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME .. "Close", EVENT_CLOSE_GUILD_BANK)
        OnCloseGuildBank()
    end
end

function FIL.SetGuildBanks(value)
    I.SV.settings.guildBanks = value or nil
    ApplyGuildBanks()
    FIL.dataRev = FIL.dataRev + 1
    FIL.RefreshBrowser()
end

function FIL.GuildBanksOn() return I.SV.settings.guildBanks == true end

local function CraftSteps(steps)
    local c = NewContainer(ACCOUNT_OWNER, "Craft Bag", "Craft Bag")
    steps[#steps + 1] = BagStep(c, BAG_VIRTUAL, {})
    steps[#steps + 1] = function()
        Store(I.acct.shared, "craftbag", c)
        return true
    end
    return steps
end

local function ScanCraftBag() RunAll(CraftSteps({})) end

local function HouseBankBags()
    local bags = {}
    for bag = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do
        if IsHouseBankBag(bag) then bags[#bags + 1] = bag end
    end
    return bags
end

local function StorageBagSteps(steps, bagId)
    local c, key
    if bagId == BAG_FURNITURE_VAULT then
        c, key = NewContainer(ACCOUNT_OWNER, "Furniture Vault", "Furniture Vault"), "vault"
    elseif IsHouseBankBag(bagId) then
        local label = CollectibleLabel(GetCollectibleForBag(bagId))
        if label == "" then label = "Storage " .. (bagId - BAG_HOUSE_BANK_ONE + 1) end
        c, key = NewContainer(ACCOUNT_OWNER, "House Storage", label), "housebank_" .. bagId
    else
        return steps
    end
    steps[#steps + 1] = BagStep(c, bagId, {})
    steps[#steps + 1] = function()
        c.size, c.used = GetBagSize(bagId), GetNumBagUsedSlots(bagId)
        Store(I.acct.shared, key, c)
        return true
    end
    return steps
end

local function ScanStorageBag(bagId) RunAll(StorageBagSteps({}, bagId)) end

-- House storage and the vault are only readable at certain times; never wipe a cache with an empty read.
local function StorageSteps(steps)
    if GetNumBagUsedSlots(BAG_FURNITURE_VAULT) > 0 then
        StorageBagSteps(steps, BAG_FURNITURE_VAULT)
    end
    for _, bag in ipairs(HouseBankBags()) do
        if GetNumBagUsedSlots(bag) > 0 then StorageBagSteps(steps, bag) end
    end
    return steps
end

local function ScanStorageIfReadable() RunAll(StorageSteps({})) end

-- Placed furniture can be read in steps as well as all at once.

-- A new reading of the house you are in, or nil when it is not a house of your own.
local function NewHouseJob()
    local houseId = GetCurrentZoneHouseId()
    if not houseId or houseId == 0 or not IsOwnerOfCurrentHouse() then return nil end
    local houseName = CollectibleLabel(GetCollectibleIdForHouse(houseId))
    return { houseId = houseId, houseName = houseName, index = {}, count = 0,
             c = NewContainer(ACCOUNT_OWNER, "Placed in House", houseName) }
end

-- Reads up to `limit` more pieces (all that are left without one). Returns true when the last
-- piece has been read.
-- A placed piece with no link is counted by its name.
local function AddNamed(c, index, itemName)
    local key = "name:" .. itemName
    local e = index[key]
    if e then
        e.q = e.q + 1
        return
    end
    e = { n = FormatName(itemName), q = 1 }
    index[key] = e
    c.items[#c.items + 1] = e
end

local function ReadFurniture(job, limit)
    local c, index = job.c, job.index
    local read = 0
    local fid = GetNextPlacedHousingFurnitureId(job.last)
    while fid do
        local itemLink, collectibleLink = GetPlacedFurnitureLink(fid, LINK_STYLE_DEFAULT)
        if itemLink and itemLink ~= "" then
            AddItem(c, index, itemLink, 1, false, false)
        elseif collectibleLink and collectibleLink ~= "" then
            AddItem(c, index, collectibleLink, 1, false, false)
        else
            local itemName = GetPlacedHousingFurnitureInfo(fid)
            if itemName and itemName ~= "" then AddNamed(c, index, itemName) end
        end
        job.count = job.count + 1
        job.last = fid
        read = read + 1
        if limit and read >= limit then return false end
        fid = GetNextPlacedHousingFurnitureId(fid)
    end
    return true
end

-- The steps of a reading of the house you are in. Answers nil (and adds nothing) when it is
-- not a house of your own, else the steps and the reading { houseId, houseName, count }.
local function HouseSteps(steps)
    local job = NewHouseJob()
    if not job then return nil end
    steps[#steps + 1] = function() return ReadFurniture(job, 1) end
    steps[#steps + 1] = function()
        Store(I.acct.shared, "house_" .. job.houseId, job.c)
        return true
    end
    return steps, job
end

-- All at once: for /ledger scan, and when something needs the data now (FlushPending).
local function ScanPlacedFurniture()
    local steps, job = HouseSteps({})
    if not steps then return false end
    RunAll(steps)
    return true, job.houseName, job.count
end

local CURRENCIES = {
    CURT_MONEY, CURT_ALLIANCE_POINTS, CURT_TELVAR_STONES, CURT_WRIT_VOUCHERS,
    CURT_TRANSMUTE_CRYSTALS, CURT_UNDAUNTED_KEYS, CURT_SEALS, CURT_ARCHIVAL_FORTUNES,
    CURT_IMPERIAL_FRAGMENTS, CURT_STYLE_STONES, CURT_TOME_POINTS, CURT_TOME_TOKENS,
    CURT_TRADE_BARS, CURT_UNDAUNTED_CRESTS, CURT_CROWNS, CURT_CROWN_GEMS,
}

-- The game's icon and a space, for a currency by its saved name. Empty for a name the game does not
-- know now (saved while the game ran in another language).
local ICON_SIZE = 18
local currencyIcons
function FIL.CurrencyIcon(name)
    if not currencyIcons then
        currencyIcons = {}
        for _, ctype in ipairs(CURRENCIES) do
            local cname = zo_strformat("<<1>>", GetCurrencyName(ctype, false, false))
            currencyIcons[cname] = ZO_Currency_GetKeyboardFormattedCurrencyIcon(ctype, ICON_SIZE) .. " "
        end
    end
    return currencyIcons[name] or ""
end

local function ReadCurrencies()
    local charC = NewContainer(I.charRec.name, "Character", "Wallet")
    local bankC = NewContainer(ACCOUNT_OWNER, "Bank", "Bank Wallet")
    local acctC = NewContainer(ACCOUNT_OWNER, "Account Wallet", "Account Wallet")
    for _, ctype in ipairs(CURRENCIES) do
        local cname = zo_strformat("<<1>>", GetCurrencyName(ctype, false, false))
        local loc = GetCurrencyPlayerStoredLocation(ctype)
        local amount = GetCurrencyAmount(ctype, loc)
        if amount > 0 then
            local target = (loc == CURRENCY_LOCATION_CHARACTER) and charC or acctC
            target.items[#target.items + 1] = { n = cname, q = amount, cur = true }
        end
        if loc == CURRENCY_LOCATION_CHARACTER and CanCurrencyBeStoredInLocation(ctype, CURRENCY_LOCATION_BANK) then
            local banked = GetCurrencyAmount(ctype, CURRENCY_LOCATION_BANK)
            if banked > 0 then
                bankC.items[#bankC.items + 1] = { n = cname, q = banked, cur = true }
            end
        end
    end
    Store(I.charRec.containers, "wallet", charC, true)
    Store(I.acct.shared, "bankwallet", bankC, true)
    Store(I.acct.shared, "acctwallet", acctC, true)
end
local ScanCurrencies = ReadCurrencies

-- The wallets are sixteen quick questions to the game: one step.
local function CurrencySteps(steps)
    steps[#steps + 1] = function()
        ReadCurrencies()
        return true
    end
    return steps
end

-- I.StopReader: the reader is further down

local function ScanEverythingReadable()
    I.StopReader()   -- a reading in steps that is under way makes room for this one
    ScanCharacterBags()
    ScanBank()
    ScanCraftBag()
    ScanCurrencies()
    ScanStorageIfReadable()
    I.charRec.updated = GetTimeStamp()
end

I.CharSteps, I.ScanCharacterBags, I.BankSteps, I.ScanBank = CharSteps, ScanCharacterBags, BankSteps, ScanBank
I.LEFT_GUILD_DAYS, I.PruneLeftGuilds, I.ApplyGuildBanks = LEFT_GUILD_DAYS, PruneLeftGuilds, ApplyGuildBanks
I.CraftSteps, I.ScanCraftBag, I.HouseBankBags, I.StorageBagSteps = CraftSteps, ScanCraftBag, HouseBankBags, StorageBagSteps
I.ScanStorageBag, I.StorageSteps, I.ScanStorageIfReadable = ScanStorageBag, StorageSteps, ScanStorageIfReadable
I.HouseSteps, I.ScanPlacedFurniture, I.ScanCurrencies = HouseSteps, ScanPlacedFurniture, ScanCurrencies
I.CurrencySteps, I.ScanEverythingReadable = CurrencySteps, ScanEverythingReadable
