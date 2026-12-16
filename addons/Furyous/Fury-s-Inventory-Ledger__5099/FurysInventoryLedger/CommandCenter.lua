-- This addon's tiles in Fury's Command Center (an optional addon): bag and bank space running
-- low, craft bag materials below the amounts on your watch list, gold on all your characters,
-- and guild store listings about to run out. The Command Center counts them every few seconds
-- and shows them on its strip and on this addon's card. Without it, nothing here runs.
local FIL = FurysInventoryLedger
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local ADDON = FIL.Theme.MENU_NAME

local DAY = 86400
local LOW_SPACE = 10          -- free slots at or below this count as low (a setting)
local ENDING_SOON = DAY       -- a listing with less than this left is "ending soon"
local ENDED_KEEP = 3 * DAY    -- listings that ran out stay on the card this long

local function Plural(n, one, many) return n == 1 and one or many end
local function Num(n) return ZO_CommaDelimitNumber(n) end

local function Settings() return FIL.GetSettings() end

------------------------------------------------------------------------------
-- D3a: bag and bank space low (on at install, the one kind of tile that is)
------------------------------------------------------------------------------
local function LowLimit() return Settings().ccLowSpace or LOW_SPACE end

-- { { place, free } } for each place at or below the limit, and the free slots of both.
local function Space()
    local bagFree = GetBagSize(BAG_BACKPACK) - GetNumBagUsedSlots(BAG_BACKPACK)
    local bankFree = GetBagUseableSize(BAG_BANK) + GetBagUseableSize(BAG_SUBSCRIBER_BANK)
        - GetNumBagUsedSlots(BAG_BANK) - GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK)
    local low, limit = {}, LowLimit()
    if bagFree <= limit then low[#low + 1] = { "Bag", bagFree } end
    if bankFree <= limit then low[#low + 1] = { "Bank", bankFree } end
    return low, bagFree, bankFree
end

CC:RegisterTile({
    id = "FurysInventoryLedger.space",
    addon = ADDON,
    name = "Bag or bank space low",
    glyph = "EsoUI/Art/Inventory/inventory_tabIcon_items_up.dds",
    essential = true,
    order = 10,
    count = function()
        local low = Space()
        local worst = "warn"
        for _, place in ipairs(low) do if place[2] <= 0 then worst = "bad" end end
        return #low, worst
    end,
    line = function()
        local low, bagFree, bankFree = Space()
        if #low == 0 then return string.format("Space is fine: bag %d free, bank %d free", bagFree, bankFree) end
        return string.format("Space low: bag %d free, bank %d free", bagFree, bankFree)
    end,
    tip = function()
        return string.format("This character's bag and your bank, when either has %d free slots or fewer (change the number in Inventory Ledger settings > Fury's Command Center). Click to open the summary.", LowLimit())
    end,
    open = function() FIL.OpenSummary() end,
})

------------------------------------------------------------------------------
-- D3b: craft bag materials below the amounts on your watch list
------------------------------------------------------------------------------
-- The watch list, as typed in the settings: one "Name = amount" per line.
local function WatchList()
    local list = {}
    for line in string.gmatch(Settings().ccWatch or "", "[^\r\n]+") do
        local name, amount = string.match(line, "^%s*(.-)%s*[=,:]%s*(%d+)%s*$")
        if not name then name, amount = string.match(line, "^%s*(.-)%s+(%d+)%s*$") end
        if name and name ~= "" then list[#list + 1] = { name = name, key = zo_strlower(name), want = tonumber(amount) } end
    end
    return list
end

-- Item links by lower-case name, from what the addon last read of the craft bag. Built again
-- only when the saved data changed.
local linksByName, linksRev = {}, nil
local function LinkByName(key)
    if linksRev ~= FIL.dataRev then
        linksByName, linksRev = {}, FIL.dataRev
        local bag = FIL.GetAccount().shared.craftbag
        for _, it in ipairs(FIL.Items(bag)) do
            if it.l then linksByName[zo_strlower(zo_strformat("<<1>>", GetItemLinkName(it.l)))] = it.l end
        end
    end
    return linksByName[key]
end

-- { { name, have, want } } for each watched material below its amount, and how many are watched.
local function LowMaterials()
    local low, list = {}, WatchList()
    if #list == 0 then return low, 0 end
    for _, entry in ipairs(list) do
        local link = LinkByName(entry.key)
        local have = 0
        if link then
            local inBag, inBank, inCraftBag = GetItemLinkStacks(link)
            have = (inBag or 0) + (inBank or 0) + (inCraftBag or 0)
        end
        if have < entry.want then low[#low + 1] = { entry.name, have, entry.want } end
    end
    return low, #list
end

CC:RegisterTile({
    id = "FurysInventoryLedger.materials",
    addon = ADDON,
    name = "Materials running low",
    glyph = "EsoUI/Art/Inventory/inventory_tabIcon_Craftbag_up.dds",
    order = 20,
    count = function() return #(LowMaterials()), "warn" end,
    line = function()
        local low, watched = LowMaterials()
        if watched == 0 then return "No materials on your watch list yet" end
        if #low == 0 then return string.format("All %d watched %s stocked", watched, Plural(watched, "material", "materials")) end
        return string.format("%d of %d watched %s running low", #low, watched, Plural(watched, "material", "materials"))
    end,
    tip = function()
        local low, watched = LowMaterials()
        if watched == 0 then return "Craft bag materials you want to keep stocked. Add them in Inventory Ledger settings > Fury's Command Center, one per line, like: Dreugh Wax = 20" end
        if #low == 0 then return "Every material on your watch list is at or above its amount." end
        local lines = { "Below the amount on your watch list (bag, bank and craft bag together):" }
        for i, row in ipairs(low) do
            if i > 10 then lines[#lines + 1] = string.format("...and %d more", #low - 10); break end
            lines[#lines + 1] = string.format("%s: %s of %s", row[1], Num(row[2]), Num(row[3]))
        end
        return table.concat(lines, "\n")
    end,
    open = function() FIL.OpenSettings() end,
})

------------------------------------------------------------------------------
-- D3c: gold on all your characters and in the bank
------------------------------------------------------------------------------
local goldName
local function GoldOf(acct)
    goldName = goldName or zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false))
    local total = 0
    local function add(cont)
        for _, it in ipairs(FIL.Items(cont)) do
            if it.cur and it.n == goldName then total = total + it.q end
        end
    end
    for _, ch in pairs(acct.chars) do add(ch.containers.wallet) end
    add(acct.shared.bankwallet)
    return total
end

CC:RegisterTile({
    id = "FurysInventoryLedger.gold",
    addon = ADDON,
    name = "Gold on all characters",
    glyph = "EsoUI/Art/Currency/currency_gold.dds",
    order = 30,
    count = function() return 0 end,
    line = function() return "Gold on all characters and in the bank: " .. FIL.Theme.Secret(Num(GoldOf(FIL.GetAccount()))) end,
    tip = function()
        local lines = { "Gold on every character of each account this addon has read, plus the bank:" }
        local keys = {}
        -- 1.8.20: in Stealth mode (LibFury) hidden accounts are left out and gold reads •••
        for key in pairs(FIL.GetAllAccounts()) do
            if not FIL.Theme.HiddenAccount(key) then keys[#keys + 1] = key end
        end
        table.sort(keys)
        for _, key in ipairs(keys) do lines[#lines + 1] = key .. ": " .. FIL.Theme.Secret(Num(GoldOf(FIL.GetAllAccounts()[key]))) end
        lines[#lines + 1] = "A character's gold updates when you log in on it. Click to open the summary."
        return table.concat(lines, "\n")
    end,
    open = function() FIL.OpenSummary() end,
})

------------------------------------------------------------------------------
-- D3d: guild store listings about to run out. The game only shows your listings at a guild
-- trader, so they are written down each time you look at them there.
------------------------------------------------------------------------------
local function ReadListings()
    local guildId = GetSelectedTradingHouseGuildId()
    if not guildId or guildId == 0 then return end
    local now = GetTimeStamp()
    local items = {}
    for index = 1, GetNumTradingHouseListings() do
        local _, name, _, stack, _, timeLeft, price = GetTradingHouseListingItemInfo(index)
        items[#items + 1] = { n = zo_strformat("<<1>>", name), q = stack, p = price, e = now + timeLeft }
    end
    local acct = FIL.GetAccount()
    acct.listings = acct.listings or {}
    acct.listings[guildId] = { name = GetGuildName(guildId), at = now, items = items }
    CC:Changed("FurysInventoryLedger.listings")
end

local function OnStoreResponse(_, responseType, result)
    if result ~= TRADING_HOUSE_RESULT_SUCCESS then return end
    if responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING or responseType == TRADING_HOUSE_RESULT_POST_PENDING
        or responseType == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
        ReadListings()
    end
end

-- Registered once this addon has loaded, not while the file is read.
EVENT_MANAGER:RegisterForEvent(FIL.name .. "Listings", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= FIL.name then return end
    EVENT_MANAGER:UnregisterForEvent(FIL.name .. "Listings", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(FIL.name .. "Listings", EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, OnStoreResponse)
end)

-- Listings ending within a day, listings that ran out in the last few days, and when the
-- oldest guild's list was read.
local function Listings()
    local soon, ended = {}, {}
    local now = GetTimeStamp()
    local listings = FIL.GetAccount().listings or {}
    local any = false
    for _, guild in pairs(listings) do
        any = true
        for _, it in ipairs(guild.items) do
            local row = { it.n, it.q, guild.name, it.e }
            if it.e > now and it.e - now <= ENDING_SOON then
                soon[#soon + 1] = row
            elseif it.e <= now and now - it.e <= ENDED_KEEP then
                ended[#ended + 1] = row
            end
        end
    end
    return soon, ended, any
end

local function Left(seconds)
    if seconds >= 3600 then return string.format("%dh", math.floor(seconds / 3600)) end
    return string.format("%dm", math.max(math.floor(seconds / 60), 1))
end

CC:RegisterTile({
    id = "FurysInventoryLedger.listings",
    addon = ADDON,
    name = "Listings ending soon",
    glyph = "EsoUI/Art/Vendor/vendor_tabIcon_sell_up.dds",
    order = 40,
    count = function()
        local soon, ended = Listings()
        return #soon + #ended, #ended > 0 and "bad" or "warn"
    end,
    line = function()
        local soon, ended, any = Listings()
        if not any then return "Listings not read yet: look at them at a guild trader" end
        if #soon + #ended == 0 then return "No listings ending today" end
        return string.format("%d %s ending today, %d ran out", #soon, Plural(#soon, "listing", "listings"), #ended)
    end,
    tip = function()
        local soon, ended, any = Listings()
        if not any then return "Your guild store listings with less than a day left, and ones that ran out. The game only shows your listings at a guild trader, so open the Listings tab there once." end
        local now = GetTimeStamp()
        local lines = {}
        for _, row in ipairs(soon) do lines[#lines + 1] = string.format("%s x%d (%s): %s left", row[1], row[2], row[3], Left(row[4] - now)) end
        for _, row in ipairs(ended) do lines[#lines + 1] = string.format("%s x%d (%s): ran out, unless it sold. Unsold items come back by mail.", row[1], row[2], row[3]) end
        if #lines > 12 then
            local more = #lines - 12
            for i = #lines, 13, -1 do lines[i] = nil end
            lines[#lines + 1] = string.format("...and %d more", more)
        end
        table.insert(lines, 1, "As of your last look at each guild's listings:")
        if #lines == 1 then lines[#lines + 1] = "Nothing ending within a day." end
        return table.concat(lines, "\n")
    end,
})

------------------------------------------------------------------------------
-- The settings for these tiles, on this addon's settings page (only with the Command Center).
------------------------------------------------------------------------------
function FIL.CommandCenterOptions(options)
    options[#options + 1] = { type = "header", name = "Command Center tiles", fixed = true, tip = "This addon's tiles on the Command Center." }
    options[#options + 1] = { type = "description",
        text = "This addon's tiles on the Command Center: bag or bank space low, materials running low, gold on all characters, and listings ending soon. Turn each one on or off in the Command Center's settings (/fury settings)." }
    options[#options + 1] = { type = "slider", name = "Space is low at this many free slots",
        tooltip = "The bag or bank space tile lights up when this character's bag or your bank has this many free slots or fewer.",
        min = 0, max = 50, step = 1, default = LOW_SPACE,
        getFunc = function() return LowLimit() end,
        setFunc = function(value) Settings().ccLowSpace = value; CC:Changed("FurysInventoryLedger.space") end }
    options[#options + 1] = { type = "editbox", name = "Materials to keep stocked",
        tooltip = "One material per line, its name as the game writes it, then = and the amount to keep, like:\nDreugh Wax = 20\nRosin = 10\nThe materials tile lights up for each one you have less of (bag, bank and craft bag together).",
        isMultiline = true, isExtraWide = true,
        getFunc = function() return Settings().ccWatch or "" end,
        setFunc = function(value) Settings().ccWatch = value; CC:Changed("FurysInventoryLedger.materials") end }
end
