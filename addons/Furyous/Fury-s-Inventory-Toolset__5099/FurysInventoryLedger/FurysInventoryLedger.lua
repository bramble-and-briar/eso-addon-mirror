-- Fury's Inventory Toolset
-- Catalogs every item you own, everywhere, and exports it in an Excel-friendly format.
-- Author: Furyous

FurysInventoryLedger = FurysInventoryLedger or {}
local FIL = FurysInventoryLedger

FIL.name    = "FurysInventoryLedger"
FIL.title   = "Fury's Inventory Toolset"
FIL.version = "2026.12.23.02"
-- The Windows tools (Excel export) can't ship in the ESOUI zip; this page has the download.
FIL.toolsUrl = "https://github.com/AlbertHoffpauir/FurysInventoryLedger#downloads"
FIL.COPY_SCENE    = "FurysInventoryLedgerCopy"
FIL.SUMMARY_SCENE = "FurysInventoryLedgerSummary"

-- Controls > Addon Keybinds: the key names are in lang/en.lua (actions in Bindings.xml)

local ACCOUNT_OWNER = "(Account)"
local ROW_MARKER    = "FIL|"     -- prefix on each saved export row, so the PowerShell exporter can find them
local PAGE_CHARS    = 28000      -- in-game copy window page size (the edit box tops out around 32k)
local HOUSE_DELAY_MS = 4000      -- give placed furniture time to load after zoning into a house
local FIRST_STEP_MS = 2000       -- 1.8.1: the login read starts this long after the loading screen

local function Msg(text, ...)
    FIL.Theme.Chat(zo_strformat(text, ...))   -- 1.6.4: the shared chat line (LibFury)
end
-- A line of chat help: no zo_strformat, so "<words>" and "|" style text shows as typed.
local function Help(text)
    FIL.Theme.Chat(text)
end

-- 2026.12.13.12: LibAsync (a required library) runs every piece of work nobody is waiting on:
-- the readings of your bags, the inventory window's list, the Summary's rows, the tooltip
-- lists. The work is cut into very small steps (one bag slot, one item, one row), and LibAsync
-- runs as many steps each frame as this computer's frame time has room for. Before, each of
-- them had its own timer and a fixed amount per turn, sized for a slow computer.
local async = LibAsync

local SV         -- whole saved-variable table
local acct       -- this account+server's data
local charRec    -- this character's record

------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------
local function Clean(s)
    if s == nil then return "" end
    s = tostring(s)
    s = s:gsub("[\t\r\n]", " ")
    return s
end

local function FormatName(s)
    if not s or s == "" then return "" end
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, s)
end

local function FormatTime(ts)
    if not ts then return "" end
    return os.date("%Y-%m-%d %H:%M", ts)
end

local function EnumString(prefix, value, noneValue)
    if value == nil or value == noneValue then return "" end
    local s = GetString(prefix, value)
    return s or ""
end

-- Set by every read; the daily totals are only rebuilt when it is set.
local dirty = true
-- 1.8.0: set only when what you own really changed (an item, a count, a character), not by a
-- read that found the same things. The saved Excel list is only rebuilt when it is set.
local exportDirty = false

-- 2026.12.13.04: making a container changes nothing by itself. Store (below) says what changed
-- once the read is done. Before, every read counted as a change, also one that found the same things.
local function NewContainer(owner, location, container)
    return { owner = owner, location = location, container = container, updated = GetTimeStamp(), items = {} }
end

-- Counts up each time the saved items change; every list made from them remembers the count it
-- was made at. 2026.12.13.05: it starts at 0, not at nothing. Since 2026.12.13.04 a login that
-- finds nothing new no longer moves it, and the inventory window (which starts out remembering
-- nothing) took "nothing" for "already shown" and stayed empty.
FIL.dataRev = 0

-- Something you own changed: the daily totals are due, and (unless only a wallet changed) every
-- list made from the items is out of date.
local function Changed(walletOnly)
    dirty = true
    if not walletOnly then FIL.dataRev = FIL.dataRev + 1 end
end

------------------------------------------------------------------------------
-- Packed items (saved data version 2)
-- A container's items are saved as one line of text each in cont.p: "qty;flags;link or name".
-- Flags: b = bound, s = stolen (item links); c = currency name; n = plain name (furniture
-- with no link). The link or name comes last, so it may hold any character.
-- While a container is being read its items sit in cont.items as small tables; Seal packs
-- them. cont.items is then left as an empty list, so a build from before 1.5.1 finds
-- nothing there instead of failing. Readers always go through FIL.Items(cont).
------------------------------------------------------------------------------
-- 2026.12.13.12: these three were weak tables (the game's memory cleaner emptied them by itself
-- some time after a container was gone). They are plain tables now, and Drop empties them at the
-- moment a container is replaced or thrown away. Nothing in the game's own code uses weak tables.
local unpacked = {}   -- container -> its items as tables, this session only
-- 1.8.0: each container's rows for the copy window and the Excel list (see ContainerRows)
local rowCache = {}   -- container -> { acct, rows, lines }
local idLists = {}    -- container -> { [item ID] = quantity }, for the tooltip line (Features.lua)
FIL.idLists = idLists

-- A container that is no longer kept: forget everything remembered for it.
local function Drop(cont)
    if not cont then return end
    unpacked[cont] = nil
    rowCache[cont] = nil
    idLists[cont] = nil
end

local function PackItem(it)
    if it.l then
        return it.q .. ";" .. (it.b and "b" or "") .. (it.s and "s" or "") .. ";" .. it.l
    end
    return it.q .. ";" .. (it.cur and "c" or "n") .. ";" .. (it.n or "")
end

local function UnpackItem(line)
    local q, flags, rest = line:match("^(%d+);(%a*);(.*)$")
    if not q then return nil end
    q = tonumber(q)
    if flags == "c" then return { n = rest, q = q, cur = true } end
    if flags == "n" then return { n = rest, q = q } end
    local it = { l = rest, q = q }
    if flags:find("b", 1, true) then it.b = true end
    if flags:find("s", 1, true) then it.s = true end
    return it
end

local function SameItem(a, b)
    return a ~= nil and b ~= nil and a.l == b.l and a.n == b.n and a.q == b.q
        and (a.b or false) == (b.b or false) and (a.s or false) == (b.s or false) and (a.cur or false) == (b.cur or false)
end

-- Packs a container's items. Each line is read back and compared first; if any item does
-- not survive the trip the container is left exactly as it was (old layout, still readable).
local function Seal(cont)
    local items = cont.items
    local lines = {}
    for i, it in ipairs(items) do
        local line = PackItem(it)
        if not SameItem(it, UnpackItem(line)) then return cont end
        lines[i] = line
    end
    cont.p = lines
    cont.items = {}
    unpacked[cont] = items
    return cont
end

-- The items of a container as a list of tables, whichever layout it was saved in.
local function Items(cont)
    if not cont then return {} end
    if not cont.p then return cont.items or {} end
    local items = unpacked[cont]
    if not items then
        items = {}
        for _, line in ipairs(cont.p) do items[#items + 1] = UnpackItem(line) end
        unpacked[cont] = items
    end
    return items
end

-- Puts a freshly read container in place. When it holds exactly what the old one held, the
-- Excel list does not need a rebuild for it.
local function SameContents(a, b)
    if not a or not b or not a.p or not b.p or #a.p ~= #b.p then return false end
    if a.owner ~= b.owner or a.location ~= b.location or a.container ~= b.container then return false end
    for i = 1, #a.p do
        if a.p[i] ~= b.p[i] then return false end
    end
    return true
end

-- 2026.12.13.04: a read that found exactly what the saved container holds keeps that container
-- (with the new time and sizes) and changes nothing else: its lists stay, the inventory window
-- does not build its list again, the daily totals are not counted again. walletOnly: a wallet
-- holds currencies, never items, so a change in one leaves the item lists alone.
local function Store(tbl, key, cont, walletOnly)
    Seal(cont)
    local old = tbl[key]
    if SameContents(old, cont) then
        old.updated, old.size, old.used = cont.updated, cont.size, cont.used
        rowCache[old] = nil   -- its copy window rows carry the time of the read
        Drop(cont)            -- 2026.12.13.12: the new copy is thrown away
        return
    end
    exportDirty = true
    Drop(old)                 -- 2026.12.13.12: the old copy is replaced
    tbl[key] = cont
    Changed(walletOnly)
end

-- Adds one stack to a container, merging identical items (same link, bound and stolen state).
local function AddItem(cont, index, link, qty, bound, stolen)
    if not link or link == "" or not qty or qty <= 0 then return end
    local key = link .. (bound and "#b" or "") .. (stolen and "#s" or "")
    local entry = index[key]
    if entry then
        entry.q = entry.q + qty
    else
        entry = { l = link, q = qty, b = bound or nil, s = stolen or nil }
        index[key] = entry
        cont.items[#cont.items + 1] = entry
    end
end

-- Reads one slot of a real bag into a container record.
local function ReadSlot(cont, index, bagId, slot)
    local link = GetItemLink(bagId, slot, LINK_STYLE_DEFAULT)
    if link ~= "" then
        local stack = GetSlotStackSize(bagId, slot)
        AddItem(cont, index, link, stack, IsItemBound(bagId, slot), IsItemStolen(bagId, slot))
    end
end

------------------------------------------------------------------------------
-- 2026.12.13.12: a reading is a list of steps. A step is a function that does one small thing
-- (reads one bag slot or one furniture piece, puts one finished container in place) and answers
-- true once it has nothing left to do. RunAll does a whole list here and now, for the moments
-- something needs the data at once (logout, the copy window, /ledger scan). The reader further
-- down hands the same steps to LibAsync one at a time.
------------------------------------------------------------------------------
local function RunAll(steps)
    for _, step in ipairs(steps) do
        while not step() do end
    end
end

-- The step that reads a real bag into a container record, one slot per call.
local function BagStep(cont, bagId, index)
    if bagId == BAG_VIRTUAL then
        local last
        return function()
            last = GetNextVirtualBagSlotId(last)
            if not last then return true end
            ReadSlot(cont, index, bagId, last)
        end
    end
    local slot, size = 0, nil
    return function()
        size = size or GetBagSize(bagId)
        if slot >= size then return true end
        ReadSlot(cont, index, bagId, slot)
        slot = slot + 1
    end
end

local function CollectibleLabel(collectibleId)
    if not collectibleId or collectibleId == 0 then return "" end
    local name = zo_strformat("<<1>>", GetCollectibleName(collectibleId))
    local nick = GetCollectibleNickname(collectibleId)
    if nick and nick ~= "" then
        return zo_strformat("<<1>>", nick) .. " (" .. name .. ")"
    end
    return name
end

------------------------------------------------------------------------------
-- Scanners
------------------------------------------------------------------------------
local function CharSteps(steps)
    local name = charRec.name
    local bag = NewContainer(name, "Character", "Backpack")
    steps[#steps + 1] = BagStep(bag, BAG_BACKPACK, {})
    steps[#steps + 1] = function()
        bag.size, bag.used = GetBagSize(BAG_BACKPACK), GetNumBagUsedSlots(BAG_BACKPACK)
        Store(charRec.containers, "backpack", bag)
        return true
    end

    local worn = NewContainer(name, "Character", "Equipped")
    steps[#steps + 1] = BagStep(worn, BAG_WORN, {})
    steps[#steps + 1] = function()
        Store(charRec.containers, "worn", worn)
        return true
    end

    if HasActiveCompanion() then
        local defId = GetActiveCompanionDefId()
        local compName = zo_strformat("<<1>>", GetCompanionName(defId))
        -- 2026.12.13.07: a companion's gear is the same on every character of the account, so it is
        -- kept once per account (it was kept once per character that had the companion out, and
        -- one ring counted once for each of them).
        local comp = NewContainer(ACCOUNT_OWNER, "Companion", compName .. " (equipped)")
        steps[#steps + 1] = BagStep(comp, BAG_COMPANION_WORN, {})
        steps[#steps + 1] = function()
            Store(acct.shared, "companion_" .. defId, comp)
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
        Store(acct.shared, "bank", c)
        return true
    end
    return steps
end

local function ScanBank() RunAll(BankSteps({})) end

-- 2026.12.08.14: guild banks (opt-in, Inventory Toolset settings > Inventory window). Read when you
-- open one, kept in acct.guild by guild id, apart from what you own: the summary, Find, tooltips
-- and the Excel file never see them, only the inventory window does. A guild bank is the same for
-- every member, so a read on one account replaces the copy another account on this server made.
-- 2026.12.13.12: read a slot at a time through LibAsync, not all in one frame (a full guild
-- bank is 500 slots). An item moving, another guild picked or the bank closing while it reads
-- drops the reading (StopGuildRead); nothing half-read is ever saved.
local guildTask = async:Create(FIL.name .. "GuildBankRead")
local function StopGuildRead() guildTask:Cancel() end

-- Puts a freshly read guild bank in place.
local function StoreGuildBank(guildId, c)
    -- Same rule as house storage: never replace a saved copy with an empty read (not loaded yet).
    if #c.items == 0 then return end
    c.guildId = guildId
    Seal(c)
    local world = GetWorldName()
    for key, a in pairs(SV.accounts) do
        if a ~= acct and a.guild and key:find("(" .. world .. ")", 1, true) then
            Drop(a.guild[guildId])   -- 2026.12.13.12
            a.guild[guildId] = nil
        end
    end
    acct.guild = acct.guild or {}
    -- 2026.12.13.04: the same things as last time: nothing changed, nothing to build again
    local old = acct.guild[guildId]
    if SameContents(old, c) then
        old.updated = c.updated
        Drop(c)   -- 2026.12.13.12
        return
    end
    Drop(old)     -- 2026.12.13.12
    acct.guild[guildId] = c
    FIL.dataRev = FIL.dataRev + 1
    -- 2026.12.12.01: the inventory window follows in steps, not in this same frame
    if FIL.QueueBrowserRefresh then FIL.QueueBrowserRefresh() end
end

-- 2026.12.21.05 (Albert): guild banks of guilds you left are kept for a number of days (slider,
-- 30 recommended), then removed so old banks never slow the addon. The first login a guild is
-- missing marks the bank with the time; a guild that shows up again clears the mark. Only this
-- account's banks (other accounts' guilds can't be checked from here). To keep one, the copy
-- window lists each saved guild bank.
local LEFT_GUILD_DAYS = 30
function FIL.LeftGuildDays() return SV.settings.leftGuildDays or LEFT_GUILD_DAYS end
local function PruneLeftGuilds()
    if not acct.guild or next(acct.guild) == nil then return end
    local member = {}
    for i = 1, GetNumGuilds() do member[GetGuildId(i)] = true end
    local now, keep = GetTimeStamp(), FIL.LeftGuildDays() * 86400
    local removed = false
    for guildId, c in pairs(acct.guild) do
        if member[guildId] then
            c.leftAt = nil
        elseif not c.leftAt then
            c.leftAt = now
        elseif now - c.leftAt >= keep then
            Drop(c)
            acct.guild[guildId] = nil
            removed = true
        end
    end
    if removed then
        FIL.dataRev = FIL.dataRev + 1
        if FIL.QueueBrowserRefresh then FIL.QueueBrowserRefresh() end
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
        -- 2026.12.13.04: only the stack size. GetSlotStackSize also answers the largest stack, which
        -- landed in AddItem's "bound" place: every guild bank item was marked bound and the bank
        -- could not be packed.
        if link ~= "" then AddItem(c, index, link, (GetSlotStackSize(BAG_GUILDBANK, last))) end
        return true   -- LibAsync calls this again for the next slot
    end)
end

local GUILD_BANK_EVENTS = { EVENT_GUILD_BANK_ITEM_ADDED, EVENT_GUILD_BANK_ITEM_REMOVED, EVENT_GUILD_BANK_UPDATED_QUANTITY }
local GUILD_BANK_NAME = FIL.name .. "GuildBank"
-- 2026.12.13.04: true once the game says this guild's bank has loaded (EVENT_GUILD_BANK_ITEMS_READY),
-- false again when the bank opens or another guild is picked. Nothing is read before that; the
-- game's own bank window waits for the same sign. Before, a read started one second after the
-- bank opened, loaded or not.
local guildBankReady = false

-- Items moving in and out while it is open: one read a second after the last change
-- (2026.12.12.01: was half a second; a run of deposits or withdrawals is read once, at its end).
local function OnGuildBankChanged()
    EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
    StopGuildRead()   -- 2026.12.13.12: a reading under way is dropped; it starts over two seconds later
    if not guildBankReady then return end
    -- 2026.12.13.09: two seconds after the last change (it was one)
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
    if SV.settings.guildBanks then
        EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME .. "Open", EVENT_OPEN_GUILD_BANK, OnOpenGuildBank)
        EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME .. "Close", EVENT_CLOSE_GUILD_BANK, OnCloseGuildBank)
    else
        EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME .. "Open", EVENT_OPEN_GUILD_BANK)
        EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME .. "Close", EVENT_CLOSE_GUILD_BANK)
        OnCloseGuildBank()
    end
end

function FIL.SetGuildBanks(value)
    SV.settings.guildBanks = value or nil
    ApplyGuildBanks()
    FIL.dataRev = FIL.dataRev + 1
    if FIL.RefreshBrowser then FIL.RefreshBrowser() end
end

function FIL.GuildBanksOn() return SV.settings.guildBanks == true end

local function CraftSteps(steps)
    local c = NewContainer(ACCOUNT_OWNER, "Craft Bag", "Craft Bag")
    steps[#steps + 1] = BagStep(c, BAG_VIRTUAL, {})
    steps[#steps + 1] = function()
        Store(acct.shared, "craftbag", c)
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
        Store(acct.shared, key, c)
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

-- 2026.12.13.04: placed furniture can be read in steps as well as all at once. A house can hold
-- 700 pieces, and all of them were read in one frame four seconds after every arrival in a
-- house of your own. 2026.12.13.12: the steps are one piece each and run through the reader
-- (LibAsync); it was 100 pieces every tenth of a second on a timer of its own.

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
            if itemName and itemName ~= "" then
                local key = "name:" .. itemName
                local e = index[key]
                if e then e.q = e.q + 1 else
                    e = { n = FormatName(itemName), q = 1 }
                    index[key] = e
                    c.items[#c.items + 1] = e
                end
            end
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
        Store(acct.shared, "house_" .. job.houseId, job.c)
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

local function ReadCurrencies()
    local charC = NewContainer(charRec.name, "Character", "Wallet")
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
    Store(charRec.containers, "wallet", charC, true)
    Store(acct.shared, "bankwallet", bankC, true)
    Store(acct.shared, "acctwallet", acctC, true)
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

local StopReader   -- the reader is further down

local function ScanEverythingReadable()
    StopReader()   -- 2026.12.13.12: a reading in steps that is under way makes room for this one
    ScanCharacterBags()
    ScanBank()
    ScanCraftBag()
    ScanCurrencies()
    ScanStorageIfReadable()
    charRec.updated = GetTimeStamp()
end

------------------------------------------------------------------------------
-- Debounced rescans
------------------------------------------------------------------------------
local openStorageBag = nil
local pending = {}

-- 1.8.1: an item or currency change only notes WHAT changed (a flag, nothing else). The bags are read
-- again later, all at once: when you open the summary, the copy window, Find or a tooltip line, and
-- on the way out of the game (logout, character switch, quit, reload). Before, every change (each
-- writ hand-in, each loot) re-read the whole backpack, the craft bag and the wallet 1.5 seconds
-- later, and again at every loading screen. On a writ run that was heavy work every few seconds.
local reading   -- 2026.12.13.12: the part the reader is in the middle of (see "The reader" below)
local function HasPending()
    return reading ~= nil or next(pending) ~= nil
end

-- 2026.12.13.09: read only when it is calm. While you play, nothing is read at a crafting
-- station, in a fight, or within two seconds of the last item or currency change. The game is
-- busy with your bags at exactly those moments (crafting, a run of deposits, selling), and that
-- is when a reading used to start. The readings wait and run once things are quiet.
local CALM_MS = 2000
local lastChangeMs = 0
local function Touch() lastChangeMs = GetGameTimeMilliseconds() end
local function AtStation() return GetCraftingInteractionType() ~= CRAFTING_TYPE_INVALID end
local worldReady = false   -- false from the moment a loading screen starts until you are back in the world
local function Calm()
    if not worldReady or IsUnitInCombat("player") or AtStation() then return false end
    return GetGameTimeMilliseconds() - lastChangeMs >= CALM_MS
end
FIL.Calm = Calm

------------------------------------------------------------------------------
-- The reader (2026.12.13.12)
-- One LibAsync task reads whatever is noted in `pending`, for every reading nobody is waiting
-- on: the one after login, the one an item tooltip asks for, the one the inventory window asks
-- for, and placed furniture. LibAsync calls ReaderStep again and again, as many times each
-- frame as this computer's frame time has room for, and each call does one small step (one
-- bag slot). So a fast computer is done in a few frames and a slow one takes more frames, and
-- neither drops frames for it. It replaces four timers that each did a fixed amount per turn
-- (a whole bag every tenth or half of a second, 100 furniture pieces every tenth).
-- A part is only begun when it is calm (see Calm above). An item or currency change, a fight
-- or a crafting station while a part is being read drops what was read of it so far, and the
-- part is read again from its start once it is calm: nothing half-read is ever saved.
------------------------------------------------------------------------------
local PARTS = { "char", "cur", "bank", "craft", "storage", "storageAll", "house" }
local READ_WAIT_MS = 500     -- not calm: look again this much later
local readTask = async:Create(FIL.name .. "Reader")
local readerOn = false       -- the task is running, or waiting for calm
-- Placed furniture needs a few seconds to load after you arrive in a house or move a piece
-- (QueueHouse). Until then the reader leaves it alone.
local houseSettling = false

local function PartSteps(what)
    local steps = {}
    if what == "char" then
        CharSteps(steps)
        CurrencySteps(steps)
    elseif what == "cur" then
        CurrencySteps(steps)
    elseif what == "bank" then
        BankSteps(steps)
    elseif what == "craft" then
        CraftSteps(steps)
    elseif what == "storage" then
        if openStorageBag then StorageBagSteps(steps, openStorageBag) end
    elseif what == "storageAll" then
        StorageSteps(steps)
    elseif what == "house" then
        local _, job = HouseSteps(steps)
        return steps, job and job.houseId
    end
    return steps
end

local function NextPart()
    for _, what in ipairs(PARTS) do
        if pending[what] and not (what == "house" and houseSettling) then return what end
    end
end

-- Answers true while it wants to be called again (LibAsync's rule for a task function).
local function ReaderStep(task)
    local r = reading
    if not r then
        local what = NextPart()
        if not what then
            readerOn = false
            return false
        end
        if not Calm() then
            task:Delay(READ_WAIT_MS, ReaderStep)
            return false
        end
        pending[what] = nil
        if what == "char" then pending.cur = nil end   -- the wallets are read with the bags
        r = { what = what, at = 1, busy = true }
        reading = r
        r.steps, r.houseId = PartSteps(what)
        r.busy = nil
        return true
    end
    if not Calm() then
        pending[r.what] = true
        reading = nil
        return true
    end
    -- you left the house while its furniture was being read: dropped, read on your next visit
    if r.houseId and GetCurrentZoneHouseId() ~= r.houseId then
        reading = nil
        return true
    end
    local step = r.steps[r.at]
    if not step then
        reading = nil
        charRec.updated = GetTimeStamp()
        return true
    end
    r.busy = true
    local done = step()
    r.busy = nil
    if done then r.at = r.at + 1 end
    return true
end

local function StartReader(delay)
    -- A step failed (the game showed the error) and LibAsync stopped the task: that part is
    -- dropped and the reader may start again for the others.
    if reading and reading.busy then reading, readerOn = nil, false end
    if readerOn or not HasPending() then return end
    readerOn = true
    readTask:Delay(delay or 0, ReaderStep)
end
function FIL.FlushSoon() StartReader(100) end

-- Stops the reader. The part it was in the middle of is noted as still to read.
function StopReader()
    readTask:Cancel()
    readerOn = false
    if reading then
        if not reading.busy then pending[reading.what] = true end
        reading = nil
    end
end

-- Everything that is noted, here and now. For the moments something needs the data at once.
local function FlushPending()
    -- a house you just entered is still loading its furniture: that one read keeps waiting for
    -- its own timer, or a half-loaded list would replace the saved one
    local settling = houseSettling
    if not settling then EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce") end
    StopReader()
    if not HasPending() then return end
    if pending.char then ScanCharacterBags(); ScanCurrencies() end
    if pending.cur and not pending.char then ScanCurrencies() end
    if pending.bank then ScanBank() end
    if pending.craft then ScanCraftBag() end
    if pending.storage and openStorageBag then ScanStorageBag(openStorageBag) end
    if pending.storageAll then ScanStorageIfReadable() end
    if pending.house and not settling then ScanPlacedFurniture() end
    charRec.updated = GetTimeStamp()
    pending = settling and { house = true } or {}
end

-- 1.8.1: the full read at login, in steps (the reader), starting two seconds after the loading
-- screen. Anything that needs the data before it is done (the summary, logout) reads the rest
-- at once.
local function ReadInParts()
    pending.char, pending.bank, pending.craft, pending.storageAll = true, true, true, true
    StartReader(FIRST_STEP_MS)
end

-- Notes that something needs reading again. No reading here.
-- 2026.12.22.02: the old five-minute quiet read (off since 2026.12.13.10, a crash suspect) is
-- removed. What changed is read when a tooltip or an Inventory Toolset window asks, and on the
-- way out of the game.
local function Mark(what)
    pending[what] = true
    Touch()   -- 2026.12.13.09
end

-- Placed furniture can only be read while you are in the house, so it still gets a short timer:
-- the game needs a few seconds to load it. Then the reader reads it, a piece per step.
-- A piece placed or taken while a reading runs starts this over.
local function DropHouseRead()
    if reading and reading.what == "house" then reading = nil end
end

local function QueueHouse(delay)
    pending.house = true
    houseSettling = true
    DropHouseRead()
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
    EVENT_MANAGER:RegisterForUpdate(FIL.name .. "Debounce", delay, function()
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
        houseSettling = false
        StartReader()
    end)
end

local function OnSlotUpdate(_, bagId)
    if bagId == BAG_BACKPACK or bagId == BAG_WORN or bagId == BAG_COMPANION_WORN then
        Mark("char")
    elseif bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK then
        Mark("bank")
    elseif bagId == BAG_VIRTUAL then
        Mark("craft")
    elseif bagId == openStorageBag then
        Mark("storage")
    end
end

local function OnOpenBank(_, bankBag)
    if bankBag == BAG_FURNITURE_VAULT or IsHouseBankBag(bankBag) then
        openStorageBag = bankBag
        -- 2026.12.13.09: noted here and read two seconds later by the calm reader (or when the
        -- chest closes), not in the frame the chest opens
        Mark("storage")
    else
        Mark("bank")
    end
end

local function OnCloseBank()
    if openStorageBag then
        -- 2026.12.13.12: closed while the reader was in the middle of this chest: read it here
        if reading and reading.what == "storage" then
            reading = nil
            pending.storage = true
        end
        if pending.storage then ScanStorageBag(openStorageBag) end   -- 2026.12.13.09: only when not read yet
        openStorageBag = nil
        pending.storage = nil
    end
end

-- The full read happens once per login or reload. After that the item, bank and currency
-- events only note what changed, and it is read when it is needed (see FlushPending).
local firstActivation = true

local WARM_DELAY_MS = 20000   -- 1.8.18: after the login reading (ReadInParts)

local function OnPlayerActivated()
    worldReady = true
    Touch()
    if firstActivation then
        firstActivation = false
        ReadInParts()
        -- 1.8.18: the Summary's rows are made ahead, a few per frame, once the login reading is done.
        zo_callLater(FIL.WarmSummary, WARM_DELAY_MS)
        -- 2026.12.08.04: the inventory window joins the game screens its switches name (nothing is
        -- built when they are all off), and its list is made ahead 25 seconds later.
        FIL.ApplyBrowserDock()
        zo_callLater(FIL.WarmBrowser, WARM_DELAY_MS + 5000)
        -- 2026.12.08.22: the item tooltip line's index is made ahead too (only with that line on)
        zo_callLater(FIL.WarmOwned, WARM_DELAY_MS + 10000)
        -- 2026.12.21.05: old guild banks, once per login, well after the login reading
        zo_callLater(function() PruneLeftGuilds() end, WARM_DELAY_MS + 15000)
        -- 1.6.2: one line on a new install, like every Fury addon.
        if FIL.newInstall then
            FIL.Theme.Welcome(SV, "welcomeShown", GetString(SI_FURYSINVENTORYLEDGER_WELCOME_TYPE_FLEDGER_FOR_THE_SUMMARY))
        end
    end
    if GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse() then
        QueueHouse(HOUSE_DELAY_MS)
    end
end

local function OnFurnitureChanged()
    if IsOwnerOfCurrentHouse() then QueueHouse(3000) end
end

------------------------------------------------------------------------------
-- Export
------------------------------------------------------------------------------
local HEADERS = {
    "Account", "Character", "Location", "Container", "Item", "Qty", "Quality",
    "Item Type", "Sub Type", "Equip Slot", "Armor/Weapon", "Trait", "Set", "Style",
    "Level", "CP", "Bound", "Stolen", "Crafted", "Vendor Value (each)", "Vendor Value (total)",
    "Item ID", "Scanned", "Item Link",
}
local LINK_COL = #HEADERS

local infoCache = {}
local function LinkInfo(link)
    local info = infoCache[link]
    if info then return info end
    info = {}
    if link:find(":collectible:", 1, true) then
        info.name = FormatName(GetCollectibleName(GetCollectibleIdFromLink(link)))
        info.itype = "Collectible"
        info.value = 0
        info.id = GetCollectibleIdFromLink(link) or ""
    else
        local itemType, specType = GetItemLinkItemType(link)
        local equipType = GetItemLinkEquipType(link)
        local armorType = GetItemLinkArmorType(link)
        local weaponType = GetItemLinkWeaponType(link)
        local traitType = GetItemLinkTraitInfo(link)
        local hasSet, setName = GetItemLinkSetInfo(link, false)
        info.name    = FormatName(GetItemLinkName(link))
        info.qnum    = GetItemLinkDisplayQuality(link)
        info.quality = EnumString("SI_ITEMDISPLAYQUALITY", info.qnum)
        info.itype   = EnumString("SI_ITEMTYPE", itemType, ITEMTYPE_NONE)
        info.stype   = EnumString("SI_SPECIALIZEDITEMTYPE", specType, SPECIALIZED_ITEMTYPE_NONE)
        info.equip   = EnumString("SI_EQUIPTYPE", equipType, EQUIP_TYPE_INVALID)
        if armorType and armorType ~= ARMORTYPE_NONE then
            info.gear = EnumString("SI_ARMORTYPE", armorType)
        elseif weaponType and weaponType ~= WEAPONTYPE_NONE then
            info.gear = EnumString("SI_WEAPONTYPE", weaponType)
        end
        info.trait   = EnumString("SI_ITEMTRAITTYPE", traitType, ITEM_TRAIT_TYPE_NONE)
        info.set     = hasSet and FormatName(setName) or ""
        if equipType ~= EQUIP_TYPE_INVALID then
            local style = GetItemLinkItemStyle(link)
            if style and style ~= 0 then info.style = zo_strformat("<<1>>", GetItemStyleName(style)) end
        end
        local lvl = GetItemLinkRequiredLevel(link)
        local cp  = GetItemLinkRequiredChampionPoints(link)
        info.level   = (lvl and lvl > 0) and lvl or ""
        info.cp      = (cp and cp > 0) and cp or ""
        info.crafted = IsItemLinkCrafted(link) and "Yes" or ""
        info.value   = GetItemLinkValue(link, false)
        info.id      = GetItemLinkItemId(link)
    end
    infoCache[link] = info
    return info
end

-- 1.8.0: each container's rows are built once per session and kept until the container is
-- read again with different contents, so a later rebuild only redoes what changed.
local function ContainerRows(acctKey, cont)
    local cached = rowCache[cont]
    if cached and cached.acct == acctKey then return cached end
    local rows = {}
    local scanned = FormatTime(cont.updated)
    for _, it in ipairs(Items(cont)) do
        local r
        if it.l then
            local info = LinkInfo(it.l)
            r = {
                acctKey, cont.owner, cont.location, cont.container, info.name, it.q, info.quality or "",
                info.itype or "", info.stype or "", info.equip or "", info.gear or "", info.trait or "",
                info.set or "", info.style or "", info.level or "", info.cp or "",
                it.b and "Yes" or "", it.s and "Yes" or "", info.crafted or "",
                info.value, info.value * it.q, info.id or "", scanned, it.l,
            }
        else
            r = {
                acctKey, cont.owner, cont.location, cont.container, it.n or "", it.q, "",
                it.cur and "Currency" or "Furniture", "", "", "", "", "", "", "", "",
                "", "", "", "", "", "", scanned, "",
            }
        end
        for i = 1, #r do r[i] = Clean(r[i]) end
        rows[#rows + 1] = r
    end
    -- Within a container: by item name, then link, bound and stolen to settle ties.
    local keys = {}
    for _, r in ipairs(rows) do keys[r] = table.concat({ r[5], r[LINK_COL], r[17], r[18] }, "\1") end
    table.sort(rows, function(x, y) return keys[x] < keys[y] end)
    cached = { acct = acctKey, rows = rows }
    rowCache[cont] = cached
    return cached
end

-- Every container in order (account, owner, location, container). Account-wide containers get
-- an empty owner so they sort ahead of characters. Sorting a few hundred containers instead of
-- thousands of rows keeps the rebuild light.
local function SortedContainers()
    local list, keys = {}, {}
    local function add(acctKey, cont)
        if not cont then return end
        local owner = (cont.owner == ACCOUNT_OWNER) and "" or ("\2" .. Clean(cont.owner))
        local entry = ContainerRows(acctKey, cont)
        list[#list + 1] = entry
        keys[entry] = table.concat({ Clean(acctKey), owner, Clean(cont.location), Clean(cont.container) }, "\1")
    end
    for acctKey, a in pairs(SV.accounts) do
        for _, ch in pairs(a.chars) do
            for _, cont in pairs(ch.containers) do add(acctKey, cont) end
        end
        for _, cont in pairs(a.shared) do add(acctKey, cont) end
    end
    table.sort(list, function(x, y) return keys[x] < keys[y] end)
    return list
end

-- 1.8.20: in Stealth mode (LibFury) hidden accounts are left out and gold reads •••. Only the
-- rows on screen: the Excel file keeps everything.
local function BuildRows()
    local rows = {}
    local stealth = FIL.Theme.Stealth()
    local gold = LibFury:HidesGold() and Clean(zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false)))
    for _, entry in ipairs(SortedContainers()) do
        for _, r in ipairs(entry.rows) do
            if not (stealth and FIL.Theme.HiddenAccount(r[1])) then
                local row = r
                if gold and r[8] == "Currency" and r[5] == gold then
                    row = {}
                    for i = 1, #r do row[i] = r[i] end
                    row[6] = LibFury.MASK
                end
                rows[#rows + 1] = row
            end
        end
    end
    return rows
end

-- Writes the Excel list into the saved data. Each container's text lines are kept with its
-- rows, so an unchanged container costs only a copy. Returns how many item rows it holds.
local function SaveExport()
    local out = { ROW_MARKER .. table.concat(HEADERS, "\t") }
    for _, entry in ipairs(SortedContainers()) do
        if not entry.lines then
            local lines = {}
            for i, r in ipairs(entry.rows) do lines[i] = ROW_MARKER .. table.concat(r, "\t") end
            entry.lines = lines
        end
        for _, line in ipairs(entry.lines) do out[#out + 1] = line end
    end
    SV.export = out
    SV.exportBuilt = GetTimeStamp()
    exportDirty = false
    return #out - 1
end

-- The saved Excel list doubles the size of the saved file, so it is only made when the
-- player asks for it with "Prepare the Excel file".
-- 2026.12.13.03 (Albert): the "Keep the Excel file ready" switch is gone. It rebuilt and saved
-- the whole list at every logout; the button is now the only way.
local exportPrepared = false

local function WantsExport()
    return exportPrepared
end

-- 1.7.5: the Excel list and the daily totals are built only on the way out of the game
-- (logout, character switch, quit, reload), not at every loading screen. 1.8.0: and the list
-- only when what you own changed, redoing only the containers that changed. Building thousands of
-- rows at each port (a recruit tour ports every few seconds) is heavy work at the moment the
-- game is busiest loading the next zone.
local function SaveBeforeExit()
    FlushPending()
    local today = os.date("%Y-%m-%d", GetTimeStamp())
    local needTotals = dirty or not (acct.history and acct.history[today])
    if exportDirty and WantsExport() then SaveExport() end
    if needTotals then FIL.RecordTotals() end   -- 2026.12.13.04: no vendor value here (Summary.lua)
    dirty = false
end

-- Runs at every loading screen. 1.8.1: no reading here at all, the game is busy loading.
-- 2026.12.13.04: not the furniture either. It used to be read here when you left a house within
-- a few seconds of arriving or of moving a piece, while the game was already taking the house
-- down. Now a furniture reading that is waiting or under way is dropped; the house is read again
-- a few seconds after your next arrival.
-- Today's totals are written on the way out of the game (SaveBeforeExit).
local function OnDeactivated()
    worldReady = false
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
    houseSettling = false
    pending.house = nil
    DropHouseRead()
end

local RELOAD_TEXT = GetString(SI_FURYSINVENTORYLEDGER_ROWS_ARE_READY_FOR_EXCEL_THE)
local function ReloadNow() ReloadUI("ingame") end
local function ReloadLater() Msg(GetString(SI_FURYSINVENTORYLEDGER_THE_EXCEL_LIST_WILL_BE_WRITTEN)) end

-- Builds the list for the Windows tools now, then offers to reload so the game writes it to disk.
function FIL.PrepareExport()
    FlushPending()
    local count = SaveExport()
    exportPrepared = true
    -- 1.6.4: the pop-up is the shared one (LibFury), the same in every Fury addon.
    FIL.Theme.Confirm("Fury's Inventory Toolset", zo_strformat(RELOAD_TEXT, LibFury.Num(count)), GetString(SI_LIBFURY_THEME_RELOAD_NOW), ReloadNow, ReloadLater)
end

local function CsvField(s)
    if s:find('[,"]') then return '"' .. s:gsub('"', '""') .. '"' end
    return s
end

-- Lines for the in-game copy window (no item link column, to keep pages small).
local function BuildCopyLines(rows)
    local sep = (SV.settings.sep == "comma") and "," or "\t"
    local function join(r)
        local parts = {}
        for i = 1, LINK_COL - 1 do
            parts[i] = (sep == ",") and CsvField(r[i]) or r[i]
        end
        return table.concat(parts, sep)
    end
    local hdr = {}
    for i = 1, LINK_COL - 1 do hdr[i] = HEADERS[i] end
    local lines = { table.concat(hdr, sep) }
    for _, r in ipairs(rows) do lines[#lines + 1] = join(r) end
    return lines
end

-- 1.8.9 (Albert picked this for every Fury export): the game's text box does not draw a tab at
-- all, so tab-separated columns ran together on screen. The box you see now shows " | " where
-- the tabs are, and the text with the real tabs sits in a second, unseen text box. Select All
-- selects that one for Ctrl+C, so Excel still splits the paste into columns; the text you see
-- turns violet while it holds the selection. With the Comma separator both texts are the same.
local SEP_SHOWN = " | "
local function ShownLine(line)
    return (line:gsub("\t", SEP_SHOWN))
end

-- Returns the pages as shown and the same pages as copied.
local function Paginate(lines)
    local pages, copies, cur, copy, len = {}, {}, {}, {}, 0
    for _, line in ipairs(lines) do
        local shown = ShownLine(line)
        if len + #shown + 1 > PAGE_CHARS and #cur > 0 then
            pages[#pages + 1] = table.concat(cur, "\n")
            copies[#copies + 1] = table.concat(copy, "\n")
            cur, copy, len = {}, {}, 0
        end
        cur[#cur + 1] = shown
        copy[#copy + 1] = line
        len = len + #shown + 1
    end
    if #cur > 0 then
        pages[#pages + 1] = table.concat(cur, "\n")
        copies[#copies + 1] = table.concat(copy, "\n")
    end
    return pages, copies
end

------------------------------------------------------------------------------
-- Copy window
------------------------------------------------------------------------------
local pages, copyPages, pageIndex, rowCount = {}, {}, 1, 0
local allRows = {}                 -- every row, before the two pickers narrow it
local copyFrom, copyType = nil, nil   -- chosen picker entries (nil = everything / all types)
local ALL_FROM, ALL_TYPES = GetString(SI_FURYSINVENTORYLEDGER_EVERYTHING_ON_THIS_PC), GetString(SI_FURYSINVENTORYLEDGER_ALL_ITEM_TYPES)

local function ShowPage()
    local win = FurysInventoryLedgerWindow
    local edit = win:GetNamedChild("EditBg"):GetNamedChild("Edit")
    edit:SetText(pages[pageIndex] or "")
    win:GetNamedChild("PageLabel"):SetText(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_PAGE_OF), pageIndex, math.max(#pages, 1)))
    win:GetNamedChild("Prev"):SetEnabled(pageIndex > 1)
    win:GetNamedChild("Next"):SetEnabled(pageIndex < #pages)
end

-- The "List" picker: everything, this account, one character, or one kind of place.
local function FromChoices()
    local key = FIL.accountKey
    local list = { { name = ALL_FROM }, { name = GetString(SI_LIBFURY_W_THIS_ACCOUNT), col = 1, value = key } }
    local names = {}
    for _, ch in pairs(acct.chars) do names[#names + 1] = ch.name end
    table.sort(names)
    for _, name in ipairs(names) do list[#list + 1] = { name = name, col = 2, value = name } end
    for _, loc in ipairs({ "Bank", "Craft Bag", "House Storage", "Furniture Vault", "Placed in House" }) do
        list[#list + 1] = { name = FIL.PlaceText(loc), col = 3, value = loc }
    end
    -- 2026.12.21.05: each saved guild bank on its own (they are never part of the other lists),
    -- so a bank of a guild you left can be copied before it is removed.
    local banks = {}
    for guildId, c in pairs(acct.guild or {}) do
        banks[#banks + 1] = { name = string.format(GetString(SI_FURYSINVENTORYLEDGER_GUILD_BANK_NAMED), c.container), guild = guildId }
    end
    table.sort(banks, function(a, b) return a.name < b.name end)
    for _, entry in ipairs(banks) do list[#list + 1] = entry end
    return list
end

local function RowsFrom(choice)
    if choice and choice.guild then
        local c = acct.guild and acct.guild[choice.guild]
        return c and ContainerRows(FIL.accountKey, c).rows or {}
    end
    if not choice or not choice.col then return allRows end
    local key, out = FIL.accountKey, {}
    for _, r in ipairs(allRows) do
        if r[1] == key and r[choice.col] == choice.value then out[#out + 1] = r end
    end
    return out
end

local function ApplyCopyFilter()
    local rows = RowsFrom(copyFrom)
    if copyType then
        local out = {}
        for _, r in ipairs(rows) do
            if r[8] == copyType then out[#out + 1] = r end
        end
        rows = out
    end
    rowCount = #rows
    pages, copyPages = Paginate(BuildCopyLines(rows))
    pageIndex = 1
    local win = FurysInventoryLedgerWindow
    local sepName = (SV.settings.sep == "comma") and (GetString(SI_FURYSINVENTORYLEDGER_COMMA_SEPARATED)) or GetString(SI_FURYSINVENTORYLEDGER_COPIED_WITH_TABS_THE_MARKS_ARE)
    win:GetNamedChild("Info"):SetText(zo_strformat(
        (#pages > 1) and (GetString(SI_FURYSINVENTORYLEDGER_ROWS_ON_PAGES_ON_EACH_PAGE))
            or GetString(SI_FURYSINVENTORYLEDGER_ROWS_CLICK_SELECT_ALL_PRESS_CTRL),
        LibFury.Num(rowCount), sepName, #pages))
    ShowPage()
end

-- 2026.12.11.01: List and Type are Fury drop-downs (LibFury): "List: Bank" with an arrow, and a
-- ticked box in front of the pick in the menu.
local function CopyDrop(name)
    local T = FIL.Theme
    local button = FurysInventoryLedgerWindow:GetNamedChild(name)
    if not button.furyDropReady then
        button.furyDropReady = true
        T.SkinButton(button)
        button:SetHandler("OnClicked", function(self)
            local d = self.furyDrop
            if d then
                T.HideTip()
                T.ShowChoices(self, d.choices, d.value, d.onPick, d)
            end
        end)
        T.Tip(button, function() return button.furyDrop and button.furyDrop.tip end)
    end
    return button
end

-- The "Type" picker only offers item types that the chosen list really holds.
local function FillTypeCombo()
    local seen, types = {}, {}
    for _, r in ipairs(RowsFrom(copyFrom)) do
        local t = r[8]
        if t ~= "" and not seen[t] then seen[t] = true; types[#types + 1] = t end
    end
    table.sort(types)
    if copyType and not seen[copyType] then copyType = nil end
    local choices = { { id = "", label = ALL_TYPES } }
    for _, t in ipairs(types) do choices[#choices + 1] = { id = t, label = t } end
    FIL.Theme.SetDrop(CopyDrop("Type"), { prefix = GetString(SI_LIBFURY_W_TYPE), choices = choices, value = copyType or "", min = 200,
        tip = GetString(SI_FURYSINVENTORYLEDGER_WHICH_ITEM_TYPES_TO_LIST_ONLY),
        onPick = function(id) FIL.PickCopyType(id ~= "" and id or nil) end })
end

local function FillFromCombo()
    local choices, still, value = {}, false, 1
    local from = FromChoices()
    for i, choice in ipairs(from) do
        if copyFrom and copyFrom.name == choice.name then copyFrom, still, value = choice, true, i end
        choices[i] = { id = i, label = choice.name }
    end
    if not still then copyFrom = nil end
    FIL.Theme.SetDrop(CopyDrop("From"), { prefix = GetString(SI_FURYSINVENTORYLEDGER_LIST), choices = choices, value = value, min = 200,
        tip = GetString(SI_FURYSINVENTORYLEDGER_WHOSE_ITEMS_TO_LIST_EVERYTHING_THIS),
        onPick = function(id) FIL.PickCopyFrom(from[id]) end })
end

function FIL.PickCopyFrom(choice)
    copyFrom = choice
    FillFromCombo()
    FillTypeCombo()
    ApplyCopyFilter()
end

function FIL.PickCopyType(itemType)
    copyType = itemType
    FillTypeCombo()
    ApplyCopyFilter()
end

function FIL.OpenWindow()
    FIL.FlushPending()   -- the guarded one: never in combat, at a station or in a loading screen
    allRows = BuildRows()
    FillFromCombo()
    FillTypeCombo()
    ApplyCopyFilter()
    if FIL.copyResize then FIL.copyResize:Fit() end   -- 1.8.14: saved size, inside the screen
    SCENE_MANAGER:Show(FIL.COPY_SCENE)
end

function FIL.ToggleCopy()
    if SCENE_MANAGER:IsShowing(FIL.COPY_SCENE) then
        SCENE_MANAGER:Hide(FIL.COPY_SCENE)
    else
        FIL.OpenWindow()
    end
end

function FIL.PrevPage() if pageIndex > 1 then pageIndex = pageIndex - 1; ShowPage() end end
function FIL.NextPage() if pageIndex < #pages then pageIndex = pageIndex + 1; ShowPage() end end

local copyBox
local function CopyBox(shown)
    if copyBox then return copyBox end
    local T = FIL.Theme
    copyBox = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerWindowCopyBox", FurysInventoryLedgerWindow, CT_EDITBOX)
    copyBox:SetFont(FIL.Theme.Font(LibFury.FONT_18))
    copyBox:SetDimensions(1, 1)
    copyBox:SetAlpha(0)
    copyBox:SetAnchor(TOPLEFT, FurysInventoryLedgerWindow, TOPLEFT, 0, 0)
    copyBox:SetMultiLine(true)
    copyBox:SetNewLineEnabled(true)
    copyBox:SetMaxInputChars(32000)
    copyBox:SetHandler("OnFocusGained", function() T.Paint(shown, T.VIOLET) end)
    copyBox:SetHandler("OnFocusLost", function() T.Paint(shown, T.TEXT) end)
    copyBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    return copyBox
end

function FIL.SelectAll()
    local edit = FurysInventoryLedgerWindow:GetNamedChild("EditBg"):GetNamedChild("Edit")
    local copy = copyPages[pageIndex]
    -- The text with the real tabs is selected when it differs from what the box shows.
    if copy and copy ~= pages[pageIndex] then
        local shown = edit
        edit = CopyBox(shown)
        edit:SetText(copy)
    end
    edit:TakeFocus()
    edit:SelectAll()
end

function FIL.CloseWindow()
    if SCENE_MANAGER:IsShowing(FIL.COPY_SCENE) then SCENE_MANAGER:Hide(FIL.COPY_SCENE) end
end

-- Each window is its own scene, so Esc closes it, the mouse cursor comes up with it,
-- and opening a game menu (settings, map, inventory) hides it.
function FIL.CreateScene(sceneName, control)
    local scene = ZO_Scene:New(sceneName, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
end

------------------------------------------------------------------------------
-- Settings page (Settings > Addons > Fury's Inventory Toolset), LibAddonMenu-2.0
------------------------------------------------------------------------------
local settingsPanel

function FIL.SetBrowserDock(key, value)
    SV.settings.browserDock = SV.settings.browserDock or {}
    SV.settings.browserDock[key] = value or nil
    FIL.ApplyBrowserDock()
end

-- Every feature sits in its own box that opens and closes. 1.8.7: done by the shared file
-- (LibFury, T.Boxes), which also sorts the boxes A to Z.
local function Boxes(options)
    return FIL.Theme.Boxes(options)
end

local function BuildSettings()
    local LAM = LibAddonMenu2
    settingsPanel = LAM:RegisterAddonPanel("FurysInventoryLedgerSettings", {
        type = "panel",
        name = FIL.title,
        displayName = "|c" .. FIL.Theme.HEX.VIOLET .. FIL.title .. "|r",
        author = "Furyous",
        version = FIL.version,
        website = "https://www.esoui.com/downloads/info5099.html",
        slashCommand = "/ledgersettings",
        registerForRefresh = true,   -- 2026.12.08.05: switches that depend on another one, and box on/off names, update at once
    })
    -- 2026.12.13 (Albert, Z1/G3): f names for every slash command. The f name is only set when no other addon has it; the old name keeps working.
    if SLASH_COMMANDS["/fledgersettings"] == nil then SLASH_COMMANDS["/fledgersettings"] = function() LAM:OpenToPanel(settingsPanel) end end
    -- 2026.12.16.01: the price add-ons installed, for Market value > Prices from
    local marketNames, marketKeys = FIL.Price.Choices()
    if #marketKeys == 0 then marketNames, marketKeys = { GetString(SI_FURYSINVENTORYLEDGER_NONE_INSTALLED) }, { "none" } end
    local options = {
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_EVERY_ITEM_YOU_OWN_IN_ONE_LIST_OPENS) },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() FIL.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_WINDOW_FLEDGER_DOES),
          func = function() FIL.OpenSummary() end },

        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_COPY_WINDOW), tip = GetString(SI_FURYSINVENTORYLEDGER_THE_WHOLE_LIST_AS_TEXT_TO) },
        { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_SEPARATOR),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_HOW_COLUMNS_ARE_SEPARATED_IN_THE),
          choices = { GetString(SI_FURYSINVENTORYLEDGER_TAB), GetString(SI_FURYSINVENTORYLEDGER_COMMA) }, choicesValues = { "tab", "comma" },
          getFunc = function() return SV.settings.sep end,
          setFunc = function(value) SV.settings.sep = value end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_COPY_WINDOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_WHOLE_LIST_AS_TEXT),
          func = function() FIL.OpenWindow() end },

        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_INVENTORY_TOOLTIPS), tip = GetString(SI_FURYSINVENTORYLEDGER_HOW_MANY_OF_AN_ITEM_YOU),
          state = function() return SV.settings.tooltip == true end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_WHAT_I_OWN_ON_ITEM),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_ONE_LINE_TO_ITEM_TOOLTIPS),
          getFunc = function() return SV.settings.tooltip end,
          setFunc = function(value) SV.settings.tooltip = value; FIL.HookTooltips() end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_ONE_LINE_PER_PLACE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_INSTEAD_OF_ONE_LINE_THE_TOOLTIP),
          disabled = function() return not SV.settings.tooltip end,
          getFunc = function() return SV.settings.tooltipLines end,
          setFunc = function(value) SV.settings.tooltipLines = value end },

        -- 2026.12.08.04: the inventory window (Browser.lua), modeled on Inventory Insight.
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_INVENTORY_WINDOW), tip = GetString(SI_FURYSINVENTORYLEDGER_EVERY_ITEM_ON_EVERY_ACCOUNT_BESIDE),
          state = function()
              for _, on in pairs(SV.settings.browserDock or {}) do if on then return true end end
              return false
          end },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_A_WINDOW_WITH_EVERY_ITEM_YOU_OWN_FILTER) },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BAG),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT),
          getFunc = function() return (SV.settings.browserDock or {}).bag end,
          setFunc = function(value) FIL.SetBrowserDock("bag", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BANK),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_2),
          getFunc = function() return (SV.settings.browserDock or {}).bank end,
          setFunc = function(value) FIL.SetBrowserDock("bank", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_GUILD_BANK),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_3),
          getFunc = function() return (SV.settings.browserDock or {}).guildBank end,
          setFunc = function(value) FIL.SetBrowserDock("guildBank", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_HOUSE_STORAGE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_4),
          getFunc = function() return (SV.settings.browserDock or {}).houseBank end,
          setFunc = function(value) FIL.SetBrowserDock("houseBank", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_READ_GUILD_BANKS),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_GUILD_BANKS_TO_THE_WINDOW),
          getFunc = function() return SV.settings.guildBanks end,
          setFunc = function(value) FIL.SetGuildBanks(value) end },
        { type = "slider", name = GetString(SI_FURYSINVENTORYLEDGER_KEEP_LEFT_GUILD_BANKS),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_KEEP_LEFT_GUILD_BANKS_TIP),
          min = 1, max = 90, step = 1, default = LEFT_GUILD_DAYS,
          getFunc = function() return FIL.LeftGuildDays() end,
          setFunc = function(value) SV.settings.leftGuildDays = value end },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_WINDOW_ON_ITS_OWN),
          func = function() FIL.ToggleBrowser() end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_RESET_PLACE_AND_SIZE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_DRAG_THE_WINDOW_BY_ITS_TITLE),
          func = function() FIL.ResetBrowserSpot() end },

        -- 2026.12.16.01: market value (Price.lua)
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), tip = GetString(SI_FURYSINVENTORYLEDGER_WHAT_YOUR_ITEMS_WOULD_SELL_FOR),
          state = function() return SV.settings.market == true end },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_ADDS_WHAT_YOUR_ITEMS_WOULD_SELL_FOR_TILE) },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_MARKET_VALUE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_TURNS_ON_THE_MARKET_VALUE_TILE),
          getFunc = function() return SV.settings.market == true end,
          setFunc = function(value)
              SV.settings.market = value or nil
              if not value then FIL.Price.Stop() end
              FIL.MarketChanged()
          end },
        { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_PRICES_FROM),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_WHICH_PRICE_ADD_ON_THE_PRICES_COME_FROM),
          choices = marketNames, choicesValues = marketKeys,
          disabled = function() return not SV.settings.market or marketKeys[1] == "none" end,
          getFunc = function() return FIL.Price.Source() or "none" end,
          setFunc = function(value)
              if value ~= "none" then SV.settings.marketSource = value end
              FIL.MarketChanged()
          end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_WORTH_COLUMN_IN_THE_INVENTORY_WINDOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_SHOWS_WHAT_EACH_ROW_IS_WORTH),
          disabled = function() return not SV.settings.market end,
          getFunc = function() return not SV.settings.marketNoColumn end,
          setFunc = function(value)
              SV.settings.marketNoColumn = (not value) or nil
              FIL.MarketChanged()
          end },

        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_SCANNING), tip = GetString(SI_FURYSINVENTORYLEDGER_READING_THIS_CHARACTER_AND_YOUR_STORAGE) },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_RESCAN_NOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_READS_THIS_CHARACTER_THE_BANK_THE),
          func = function()
              ScanEverythingReadable()
              Msg(GetString(SI_FURYSINVENTORYLEDGER_RESCANNED_THIS_CHARACTER_BANK_CRAFT_BAG))
          end },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_THE_ADDON_READS_THE_CHARACTER_YOU_ARE_ON) },

    }
    -- 1.8.3: the Command Center tiles' settings, when the Command Center is installed (CommandCenter.lua)
    if FIL.CommandCenterOptions then FIL.CommandCenterOptions(options) end
    -- 1.8.23: the Windows tools box (it was "Export to Excel (Windows)") sits last, after the tiles.
    local windowsTools = {
        { type = "header", name = GetString(SI_LIBFURY_W_WINDOWS_TOOLS), fixed = true, tip = GetString(SI_FURYSINVENTORYLEDGER_ONE_SPREADSHEET_FILE_WITH_EVERY_ITEM) },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_FOR_ONE_SPREADSHEET_FILE_WITH_EVERY_ITEM_CLICK) },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_PREPARE_THE_EXCEL_FILE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_BUILDS_THE_FULL_LIST_FOR_THE),
          func = function() FIL.PrepareExport() end },
        { type = "button", name = GetString(SI_LIBFURY_W_GET_THE_WINDOWS_TOOLS),
          tooltip = GetString(SI_LIBFURY_W_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB),
          func = function() RequestOpenUnsafeURL(FIL.toolsUrl) end },
    }
    for _, option in ipairs(windowsTools) do options[#options + 1] = option end
    for _, o in ipairs(FIL.Theme.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
    for _, o in ipairs(FIL.Theme.ThemeOptions()) do options[#options + 1] = o end   -- 2026.12.19: Theme (Fury's theme / ESO theme)
    options = Boxes(options)   -- 1.8.5: each feature in its own box
    FIL.Theme.MoreOptions(options)   -- 1.6.3: the other Fury addons, at the very end (open)
    LAM:RegisterOptionControls("FurysInventoryLedgerSettings", options)
    FIL.Theme.StylePanel(settingsPanel)   -- 1.8.7: glyph and Prose Antique title
    -- 2026.12.08.07: switches changed elsewhere (Start here, /ledger commands) show right when the page opens
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == settingsPanel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", settingsPanel) end
    end)
end

-- The gear on the copy window, /ledger settings and /ledgersettings all land here.
function FIL.OpenSettings()
    LibAddonMenu2:OpenToPanel(settingsPanel)
end

------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------
local function ListCharacters()
    local seen = {}
    Msg(GetString(SI_FURYSINVENTORYLEDGER_SCANNED_CHARACTERS_FOR), GetDisplayName())
    for id, ch in pairs(acct.chars) do
        seen[id] = true
        Msg("  <<1>> - <<2>>", ch.name, FIL.ShowTime(ch.updated))
    end
    local missing = {}
    -- 2026.12.22.01: from the one list every Fury addon reads (LibFury.Chars)
    for _, entry in ipairs(LibFury.Chars.List()) do
        if not seen[entry.id] then missing[#missing + 1] = entry.name end
    end
    if #missing > 0 then
        Msg(GetString(SI_FURYSINVENTORYLEDGER_NOT_SCANNED_YET_LOG_IN_ONCE), table.concat(missing, ", "))
    else
        Msg(GetString(SI_FURYSINVENTORYLEDGER_EVERY_CHARACTER_ON_THIS_ACCOUNT_HAS))
    end
end

local function Forget(name)
    local typed = zo_strtrim(name or "")
    name = typed:lower()
    if name == "" then Msg(GetString(SI_FURYSINVENTORYLEDGER_USAGE_FLEDGER_FORGET_CHARACTER_NAME)) return end
    for id, ch in pairs(acct.chars) do
        if ch.name:lower() == name then
            if id == GetCurrentCharacterId() then Msg(GetString(SI_FURYSINVENTORYLEDGER_CAN_T_FORGET_THE_CHARACTER_YOU)) return end
            for _, cont in pairs(ch.containers or {}) do Drop(cont) end   -- 2026.12.13.12
            acct.chars[id] = nil
            dirty = true
            exportDirty = true
            Msg(GetString(SI_FURYSINVENTORYLEDGER_FORGOT), ch.name)
            return
        end
    end
    Msg(GetString(SI_FURYSINVENTORYLEDGER_NO_SCANNED_CHARACTER_NAMED_FLEDGER_CHARS), typed)
end

------------------------------------------------------------------------------
-- Start here (1.6.2): one page on how the ledger works, the same window as every Fury addon.
------------------------------------------------------------------------------
local START = {
    { title = GetString(SI_FURYSINVENTORYLEDGER_N1_GET_YOUR_THINGS_ON_THE), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_ON_EACH_CHARACTER_ONCE),
        GetString(SI_FURYSINVENTORYLEDGER_OPEN_AND_CLOSE_EACH_HOUSE_STORAGE),
        GetString(SI_FURYSINVENTORYLEDGER_THE_SUMMARY_S_STILL_TO_READ),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N2_THE_SUMMARY), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_TOTALS_WITH_THE_CHANGE_SINCE_YESTERDAY),
        GetString(SI_FURYSINVENTORYLEDGER_TYPE_PART_OF_AN_ITEM_OR),
        GetString(SI_FURYSINVENTORYLEDGER_SH_START_TOMORROW),   -- 2026.12.21.04
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N3_THE_INVENTORY_WINDOW), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_A_LIST_OF_EVERYTHING_YOU_OWN),
        GetString(SI_FURYSINVENTORYLEDGER_FILTERS_TAKE_SEVERAL_PICKS_AT_ONCE),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N4_GET_IT_OUT_OF_THE), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_EXPORT_COPY_OPENS_THE_WHOLE_LIST),
        GetString(SI_FURYSINVENTORYLEDGER_FOR_THE_FULL_FILE_USE_PREPARE),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N5_SETTINGS), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_THE_GEAR_AT_THE_TOP_RIGHT),
        GetString(SI_FURYSINVENTORYLEDGER_SH_START_EXTRAS),   -- 2026.12.21.04
        GetString(SI_FURYSINVENTORYLEDGER_TYPE_FLEDGER_HELP_ANY_TIME_FOR),
    } },
}

-- 1.8.22: this page is now "How the ledger works" (last step of Start here, /ledger guide).
function FIL.ShowStart()
    FIL.Theme.StartPage(FurysInventoryLedger_StartHere,
        zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ADDON_VERSION_EVERY_ITEM_YOU_OWN), FIL.title, FIL.version), START)
    FurysInventoryLedger_StartHereTitle:SetText(GetString(SI_FURYSINVENTORYLEDGER_HOW_THE_LEDGER_WORKS))
end

------------------------------------------------------------------------------
-- Start here (1.8.22): a first-time walkthrough with the real settings in it (LibFury, LIB 35).
-- It opens with the summary the first time on a new install; the Start here button on the
-- summary, the settings page and /ledger start bring it back.
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered; the real
-- switches and buttons stay in the steps so you try things while you read.
-- 2026.12.21.04: rebuilt after the review: open the summary first, then fill it from its Still to
-- read list; Find and the tooltip line are a step each; guild banks and the full Excel file became
-- pointer lines; the copy window has its own button; the last step lists what is on and what is off.
------------------------------------------------------------------------------
local NOTE_FIRST = GetString(SI_FURYSINVENTORYLEDGER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES)
local NOTE_MIDDLE = GetString(SI_FURYSINVENTORYLEDGER_HALFWAY_THERE_EVERYTHING_FROM_HERE_ON)
local NOTE_LAST = GetString(SI_FURYSINVENTORYLEDGER_THAT_S_THE_WHOLE_TOUR_EVERYTHING)
local walk

local function Lines(list)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    return controls
end

local function Add(controls, more)
    for _, c in ipairs(more) do controls[#controls + 1] = c end
    return controls
end

local function SummaryButton()
    return { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY), tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_OF_EVERYTHING_YOU),
        func = function() FIL.OpenSummary() end }
end

local function StepWelcome()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_WELCOME_TO_FURY_S_INVENTORY_LEDGER), note = NOTE_FIRST,
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_WELCOME_INTRO),
        controls = Lines({
            GetString(SI_FURYSINVENTORYLEDGER_SH_WELCOME_1),
            GetString(SI_FURYSINVENTORYLEDGER_SH_WELCOME_2),
            GetString(SI_FURYSINVENTORYLEDGER_SH_WELCOME_3),
            GetString(SI_FURYSINVENTORYLEDGER_SH_WELCOME_4),
        }) }
end

local function StepOpen()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY), intro = GetString(SI_FURYSINVENTORYLEDGER_SH_OPEN_INTRO),
        controls = Add(Lines({
            GetString(SI_FURYSINVENTORYLEDGER_N1_TYPE_FLEDGER_IN_CHAT_AND),
            GetString(SI_FURYSINVENTORYLEDGER_SH_OPEN_2),
        }), {
            SummaryButton(),
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_OPEN_KEY) },
        }) }
end

-- 2026.12.21.04: the summary's own Still to read list leads; the Command Center slider left this step.
local function StepFill()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_FILL_THE_LIST), intro = GetString(SI_FURYSINVENTORYLEDGER_SH_FILL_INTRO),
        controls = Add(Lines({
            GetString(SI_FURYSINVENTORYLEDGER_SH_FILL_1),
            GetString(SI_FURYSINVENTORYLEDGER_SH_FILL_2),
            GetString(SI_FURYSINVENTORYLEDGER_SH_FILL_3),
            GetString(SI_FURYSINVENTORYLEDGER_SH_FILL_DONE),
        }), { SummaryButton() }) }
end

local function StepFind()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_FIND_ANYTHING_YOU_OWN),
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_FIND_INTRO),
        controls = Add(Lines({
            GetString(SI_FURYSINVENTORYLEDGER_SH_FIND_1),
            GetString(SI_FURYSINVENTORYLEDGER_SH_FIND_2),
            GetString(SI_FURYSINVENTORYLEDGER_SH_FIND_3),
            GetString(SI_FURYSINVENTORYLEDGER_SH_FIND_CHAT),
        }), { SummaryButton() }) }
end

local function StepTooltip()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_SH_TIP_TITLE),
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_TIP_INTRO),
        controls = {
            { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_WHAT_I_OWN_ON_ITEM), suggested = true,
              tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_ONE_LINE_TO_ITEM_TOOLTIPS_2),
              getFunc = function() return SV.settings.tooltip end,
              setFunc = function(value) SV.settings.tooltip = value; FIL.HookTooltips() end },
            { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_ONE_LINE_PER_PLACE),
              tooltip = GetString(SI_FURYSINVENTORYLEDGER_INSTEAD_OF_ONE_LINE_THE_TOOLTIP_2),
              disabled = function() return not SV.settings.tooltip end,
              getFunc = function() return SV.settings.tooltipLines end,
              setFunc = function(value) SV.settings.tooltipLines = value end },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_TIP_TRY) },
        } }
end

local function StepRead()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_SH_READ_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_READ_INTRO),
        controls = Lines({
            GetString(SI_FURYSINVENTORYLEDGER_SH_READ_TILES),
            GetString(SI_FURYSINVENTORYLEDGER_SH_READ_WHERE),
            GetString(SI_FURYSINVENTORYLEDGER_SH_READ_SPLIT),
            GetString(SI_FURYSINVENTORYLEDGER_SH_READ_GOLD),
            GetString(SI_FURYSINVENTORYLEDGER_SH_READ_COLORS),
        }) }
end

local function Dock(key, name, tip)
    return { type = "checkbox", name = name, tooltip = tip,
        getFunc = function() return (SV.settings.browserDock or {})[key] end,
        setFunc = function(value) FIL.SetBrowserDock(key, value) end }
end

local function StepWindow()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_THE_INVENTORY_WINDOW),
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_WINDOW_INTRO),
        controls = {
            Dock("bag", GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BAG), GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_5)),
            Dock("bank", GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BANK), GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_6)),
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_INVENTORY_WINDOW_ON_ITS),
              func = function() FIL.ToggleBrowser() end },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_WINDOW_1) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_WINDOW_2) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_WINDOW_3) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_WINDOW_MORE) },
        } }
end

-- 2026.12.21.04: no price addon is named here; with none turned on the step says so and shows no controls.
local function StepMarket()
    local names, keys = FIL.Price.Choices()
    if #keys == 0 then
        return { title = GetString(SI_FURYSINVENTORYLEDGER_WHAT_IS_IT_ALL_WORTH_OPTIONAL),
            intro = GetString(SI_FURYSINVENTORYLEDGER_SH_WORTH_INTRO),
            controls = Lines({ GetString(SI_FURYSINVENTORYLEDGER_SH_WORTH_NONE) }) }
    end
    return { title = GetString(SI_FURYSINVENTORYLEDGER_WHAT_IS_IT_ALL_WORTH_OPTIONAL),
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_WORTH_INTRO),
        controls = {
            { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_MARKET_VALUE),
              tooltip = GetString(SI_FURYSINVENTORYLEDGER_A_MARKET_VALUE_TILE_AND_COLUMN),
              getFunc = function() return SV.settings.market == true end,
              setFunc = function(value)
                  SV.settings.market = value or nil
                  if not value then FIL.Price.Stop() end
                  FIL.MarketChanged()
              end },
            { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_PRICES_FROM),
              tooltip = GetString(SI_FURYSINVENTORYLEDGER_WHICH_PRICE_ADDON_THE_PRICES_COME),
              choices = names, choicesValues = keys,
              disabled = function() return not SV.settings.market end,
              getFunc = function() return FIL.Price.Source() or keys[1] end,
              setFunc = function(value)
                  SV.settings.marketSource = value
                  FIL.MarketChanged()
              end },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_ITEMS_WITH_NO_PRICE_SAY_NO) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_WORTH_MORE) },
        } }
end

local function StepCopy()
    return { title = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_TITLE),
        intro = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_INTRO),
        controls = {
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_1) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_2) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_3) },
            { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_COPY_WINDOW),
              tooltip = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_BUTTON_TIP),
              func = function() FIL.OpenWindow() end },
            { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_SEPARATOR),
              tooltip = GetString(SI_FURYSINVENTORYLEDGER_HOW_COLUMNS_ARE_SEPARATED_IN_THE_2),
              choices = { GetString(SI_FURYSINVENTORYLEDGER_TAB), GetString(SI_FURYSINVENTORYLEDGER_COMMA) }, choicesValues = { "tab", "comma" },
              getFunc = function() return SV.settings.sep end,
              setFunc = function(value) SV.settings.sep = value end },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_PICK) },
            { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_MORE) },
        } }
end

local function StepDone()
    -- What is on and what is off, by the names on the switches, in the order of the guide.
    local function Summary()
        local dock = SV.settings.browserDock or {}
        local switches = {
            { SI_FURYSINVENTORYLEDGER_SHOW_WHAT_I_OWN_ON_ITEM, SV.settings.tooltip },
            { SI_FURYSINVENTORYLEDGER_ONE_LINE_PER_PLACE, SV.settings.tooltip and SV.settings.tooltipLines },
            { SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BAG, dock.bag },
            { SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BANK, dock.bank },
            { SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_GUILD_BANK, dock.guildBank },
            { SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_HOUSE_STORAGE, dock.houseBank },
            { SI_FURYSINVENTORYLEDGER_READ_GUILD_BANKS, SV.settings.guildBanks },
            { SI_FURYSINVENTORYLEDGER_SHOW_MARKET_VALUE, SV.settings.market },
        }
        local on, off = {}, {}
        for _, switch in ipairs(switches) do
            local list = switch[2] and on or off
            list[#list + 1] = GetString(switch[1])
        end
        local nothing = GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_NOTHING)
        return string.format(GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_ON), #on > 0 and table.concat(on, ", ") or nothing) .. "\n"
            .. string.format(GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_OFF), #off > 0 and table.concat(off, ", ") or nothing) .. "\n"
            .. GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_NOTE)
    end
    local controls = {
        { type = "description", text = Summary },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_OF_EVERYTHING_YOU_2),
          func = function() walk:Hide() FIL.OpenSummary() end },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_INVENTORY_LEDGER_SETTINGS_WHERE_EVERY),
          func = function() walk:Hide() FIL.OpenSettings() end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_HOW_THE_LEDGER_WORKS), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ONE_PAGE_ON_HOW_THE_LEDGER),
          func = function() walk:Hide() FIL.ShowStart() end },
        { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_FORGET) },
        { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_LOOKS) },
    }
    -- With Fury's Command Center: where this addon's tiles are set (the slider used to sit in "Fill the list").
    if FIL.CommandCenterOptions then
        controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_SH_DONE_TILES) }
    end
    controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSINVENTORYLEDGER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) }
    return { title = GetString(SI_LIBFURY_W_YOURE_ALL_SET), note = NOTE_LAST, controls = controls }
end

function FIL.ShowWalkthrough()
    SV.walkthroughPending = nil
    if not walk then
        walk = FIL.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSINVENTORYLEDGER_FURY_S_INVENTORY_LEDGER_START_HERE), version = FIL.version,
            steps = { StepWelcome(), StepOpen(), StepFill(), StepFind(), StepTooltip(), StepRead(),
                      StepWindow(), StepMarket(), StepCopy(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The first time the summary opens on a new install.
function FIL.WalkthroughIfPending()
    if SV.walkthroughPending then zo_callLater(FIL.ShowWalkthrough, 200) end
end

local function Slash(args)
    local cmd, rest = (args or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "show" or cmd == "summary" then
        FIL.OpenSummary()
    elseif cmd == "copy" then
        FIL.OpenWindow()
    elseif cmd == "window" or cmd == "inv" then
        FIL.ToggleBrowser()
    elseif cmd == "export" or cmd == "excel" then
        FIL.PrepareExport()
    elseif cmd == "find" then
        FIL.FindToChat(rest)
    elseif cmd == "scan" then
        ScanEverythingReadable()
        pending.house = nil   -- read here and now, on the next line
        local ok, house, count = ScanPlacedFurniture()
        Msg(GetString(SI_FURYSINVENTORYLEDGER_RESCANNED_THIS_CHARACTER_BANK_CRAFT_BAG))
        if ok then Msg(GetString(SI_FURYSINVENTORYLEDGER_COUNTED_PLACED_FURNITURE_IN), count, house) end
    elseif cmd == "start" then
        FIL.ShowWalkthrough()
    elseif cmd == "guide" then
        FIL.ShowStart()
    elseif cmd == "settings" then
        FIL.OpenSettings()
    elseif cmd == "tools" then
        RequestOpenUnsafeURL(FIL.toolsUrl)
    elseif cmd == "chars" then
        ListCharacters()
    elseif cmd == "forget" then
        Forget(rest)
    elseif cmd == "sep" then
        if rest == "comma" or rest == "tab" then
            SV.settings.sep = rest
            Msg(GetString(SI_FURYSINVENTORYLEDGER_IN_GAME_COPY_WILL_USE_SEPARATORS), rest)
        else
            Msg(GetString(SI_FURYSINVENTORYLEDGER_USAGE_FLEDGER_SEP_TAB_OR_FLEDGER))
        end
    elseif FIL.Theme.SlashWord(cmd) then
        -- 2026.12.21.06 (one-product review, B2): the same words after every Fury command (LibFury): move, options
    else
        Help(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), FIL.title, FIL.version))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_OPEN_THE_SUMMARY))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_START_THE_START_HERE_GUIDE))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_GUIDE_HOW_THE_LEDGER_WORKS))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_FIND_WORDS_WHERE_AN_ITEM))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_WINDOW_THE_INVENTORY_WINDOW_EVERY))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_COPY_OPEN_THE_COPY_WINDOW))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_EXPORT_PREPARE_THE_FULL_EXCEL))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_SCAN_RESCAN_EVERYTHING_READABLE_RIGHT))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_CHARS_LIST_SCANNED_CHARACTERS_AND))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_FORGET_NAME_DROP_A_DELETED))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_SEP_TAB_FLEDGER_SEP_COMMA))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_SETTINGS_OPEN_THE_SETTINGS_OR))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_TOOLS_GET_THE_WINDOWS_TOOLS))
        FIL.Theme.SlashHelp("/fledger", "move", "help")
    end
end

------------------------------------------------------------------------------
-- Shared with Summary.lua
------------------------------------------------------------------------------
FIL.ACCOUNT_OWNER = ACCOUNT_OWNER
FIL.Items = Items
FIL.HouseBankBags = HouseBankBags
FIL.CollectibleLabel = CollectibleLabel
FIL.LinkInfo      = LinkInfo
FIL.FormatTime    = FormatTime
-- 1.8.7: a time as it is shown on screen and in chat, "Dec 2 3:05 PM" (or 15:05 with the 24-hour
-- clock picked in Fury's Command Center). The copy window and the Excel file keep FormatTime.
function FIL.ShowTime(ts)
    if not ts then return "" end
    return FIL.Theme.DateTime(ts)
end
-- 2026.12.13.09: the other files ask through this. At a crafting station it reads nothing and
-- they show what was known. Leaving the game (SaveBeforeExit) still reads everything.
FIL.FlushPending  = function() if worldReady and not AtStation() and not IsUnitInCombat("player") then FlushPending() end end
FIL.HasPending    = HasPending
FIL.Msg           = Msg
function FIL.GetAccount() return acct end
function FIL.GetAllAccounts() return SV.accounts end
function FIL.TooltipWanted() return SV.settings.tooltip end
function FIL.GetSettings() return SV.settings end
function FIL.GetSV() return SV end

------------------------------------------------------------------------------
-- Init
------------------------------------------------------------------------------
local function OnLoaded(_, addonName)
    if addonName ~= FIL.name then return end
    EVENT_MANAGER:UnregisterForEvent(FIL.name, EVENT_ADD_ON_LOADED)

    local newInstall
    SV, newInstall = FIL.Theme.SavedVars("FurysInventoryLedger_SV")
    -- Version 2 (1.5.1): items packed one line each. Containers saved by an older build are
    -- packed here once; Seal checks every line and leaves a container alone if it cannot.
    if (SV.dataVersion or 1) < 2 and SV.accounts then
        for _, a in pairs(SV.accounts) do
            for _, ch in pairs(a.chars or {}) do
                for _, cont in pairs(ch.containers or {}) do
                    if not cont.p and cont.items then Seal(cont) end
                end
            end
            for _, cont in pairs(a.shared or {}) do
                if not cont.p and cont.items then Seal(cont) end
            end
        end
    end
    SV.dataVersion = 2
    -- 2026.12.13.04: guild banks read by earlier builds had every item marked bound (the largest
    -- stack size sat in that place) and so were never packed. Put right once, here.
    for _, a in pairs(SV.accounts or {}) do
        for _, cont in pairs(a.guild or {}) do
            if not cont.p and cont.items then
                for _, it in ipairs(cont.items) do it.b = nil end
                Seal(cont)
            end
        end
    end
    -- 2026.12.13.07: companion gear saved per character by earlier builds moves to the account, once:
    -- the newest copy of each companion is kept, the others are dropped.
    for _, a in pairs(SV.accounts or {}) do
        a.shared = a.shared or {}
        for _, ch in pairs(a.chars or {}) do
            for key, cont in pairs(ch.containers or {}) do
                if key:find("^companion_") then
                    local have = a.shared[key]
                    if not have or (cont.updated or 0) > (have.updated or 0) then
                        cont.owner = ACCOUNT_OWNER
                        Drop(have)   -- 2026.12.13.12
                        a.shared[key] = cont
                    else
                        Drop(cont)   -- 2026.12.13.12
                    end
                    ch.containers[key] = nil
                end
            end
        end
    end
    SV.settings = SV.settings or { sep = "tab" }
    -- 2026.12.13.03: "Keep the Excel file ready" is gone. Where it was on, the list it kept leaves
    -- the saved file now; Prepare the Excel file makes one when it is wanted.
    if SV.settings.autoExport then SV.export, SV.exportBuilt = nil, nil end
    SV.settings.autoExport = nil
    -- 1.8.22: the Start here walkthrough opens with the summary the first time, on a new install only.
    if newInstall then SV.walkthroughPending = true end
    -- A list prepared by hand is dropped a day later, so it does not stay in the file for good.
    if SV.export and GetTimeStamp() - (SV.exportBuilt or 0) > 86400 then
        SV.export, SV.exportBuilt = nil, nil
    end
    SV.accounts = SV.accounts or {}
    -- The Excel list is only built by Prepare the Excel file (and again at logout if something
    -- changed after it was prepared in this session).
    exportDirty = false

    local acctKey = GetDisplayName() .. " (" .. GetWorldName() .. ")"
    FIL.accountKey = acctKey
    SV.accounts[acctKey] = SV.accounts[acctKey] or { chars = {}, shared = {} }
    acct = SV.accounts[acctKey]

    local charId = GetCurrentCharacterId()
    acct.chars[charId] = acct.chars[charId] or { containers = {} }
    charRec = acct.chars[charId]
    charRec.name = zo_strformat("<<1>>", GetUnitName("player"))

    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
    -- Only real item changes (added, removed, stack size). Skips durability, charge and other updates
    -- that fire constantly in combat and never change what you own.
    EVENT_MANAGER:AddFilterForEvent(FIL.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    -- Gold, AP, Tel Var, vouchers and the rest: keep the wallet current for the summary's running totals.
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_CURRENCY_UPDATE, function() Mark("cur") end)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_OPEN_BANK, OnOpenBank)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_CLOSE_BANK, OnCloseBank)
    ApplyGuildBanks()   -- 2026.12.08.14: only when Read guild banks is on
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_HOUSING_FURNITURE_PLACED, OnFurnitureChanged)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_HOUSING_FURNITURE_REMOVED, OnFurnitureChanged)
    -- Daily totals, and the saved Excel list when it is wanted, but only if something changed.
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_PLAYER_DEACTIVATED, OnDeactivated)
    -- 1.7.5: the game writes saved data only when you leave it, so that is when the list is built.
    -- 2026.12.23.02: Logout and Quit run the save AFTER the game's own function was called
    -- (SecurePostHook). As pre-hooks, an error in the save would have kept the game's function
    -- from running at all, so you could not have logged out. The game writes saved data when the
    -- UI is taken down, which is after this. ReloadUI stays a pre-hook: whether addon code still
    -- runs after that call is not known.
    SecurePostHook("Logout", function() SaveBeforeExit() end)
    SecurePostHook("Quit", function() SaveBeforeExit() end)
    ZO_PreHook("ReloadUI", function() SaveBeforeExit() end)

    FIL.CreateScene(FIL.COPY_SCENE, FurysInventoryLedgerWindow)
    FIL.CreateScene(FIL.SUMMARY_SCENE, FurysInventoryLedgerSummary)
    FIL.Theme.Window(FurysInventoryLedgerWindow)
    FIL.Theme.Window(FurysInventoryLedgerSummary)
    -- 1.8.7: Fury Night buttons and text boxes in both windows.
    FIL.Theme.SkinAll(FurysInventoryLedgerWindow)
    FIL.Theme.SkinAll(FurysInventoryLedgerSummary)
    -- 1.8.14 (Albert, as in the Guild Toolset): both windows resize by dragging any edge or
    -- corner. Never smaller than before, never bigger than the screen; the sizes are remembered.
    FIL.copyResize = FIL.Theme.Resizable(FurysInventoryLedgerWindow, {
        minW = 900, minH = 620,
        get = function() return SV.copySize end,
        save = function(w, h) SV.copySize = { w = w, h = h } end,
        onSize = function() FurysInventoryLedgerWindowInfo:SetWidth(FurysInventoryLedgerWindow:GetWidth() - 40) end,
    })
    FIL.summaryResize = FIL.Theme.Resizable(FurysInventoryLedgerSummary, {
        minW = 980, minH = 760,
        get = function() return SV.summarySize end,
        save = function(w, h) SV.summarySize = { w = w, h = h } end,
        onSize = function()
            if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
        end,
    })
    FIL.copyResize:Fit()
    FIL.summaryResize:Fit()
    -- The version sits beside each window title, so a build can be told apart at a glance.
    -- 1.6.2: the same header as every Fury addon (LibFury): title and version, Start here
    -- after them, the gear and close button at the right, each with a hover tip.
    local T = FIL.Theme
    T.SetTitle(FurysInventoryLedgerWindow, zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ADDON_EXPORT_COPY_TITLE), FIL.title), FIL.version)
    T.SetTitle(FurysInventoryLedgerSummary, FIL.title, FIL.version)
    T.StartButton(FurysInventoryLedgerSummary, FIL.ShowWalkthrough,
        GetString(SI_FURYSINVENTORYLEDGER_NEW_HERE_A_SHORT_GUIDE_THROUGH))
    T.CloseTip(FurysInventoryLedgerWindow:GetNamedChild("Close"))
    T.CloseTip(FurysInventoryLedgerSummary:GetNamedChild("Close"))
    -- The other Fury addons, one click each, in the title bar (LibFury).
    T.TitleIcons(FurysInventoryLedgerSummary, FurysInventoryLedgerSummary:GetNamedChild("Settings"))

    FIL.HookTooltips()
    FurysInventoryLedgerSummary:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetDefaultText(GetString(SI_FURYSINVENTORYLEDGER_FIND_AN_ITEM_OR_SET))

    FIL.Theme.Slash(Slash, "/furyledger", "/fledger", "/ledger", "/finv")   -- 2026.12.08.01: /ledger only when it is free; 2026.12.21.10: /finv (Inventory Toolset name), also only when free
    BuildSettings()
    FIL.newInstall = newInstall
end

EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_ADD_ON_LOADED, OnLoaded)
