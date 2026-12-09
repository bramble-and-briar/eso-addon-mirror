-- Fury's Inventory Ledger
-- Catalogs every item you own, everywhere, and exports it in an Excel-friendly format.
-- Author: Furyous

FurysInventoryLedger = FurysInventoryLedger or {}
local FIL = FurysInventoryLedger

FIL.name    = "FurysInventoryLedger"
FIL.title   = "Fury's Inventory Ledger"
FIL.version = "2026.12.08.22"
-- The Windows tools (Excel export) can't ship in the ESOUI zip; this page has the download.
FIL.toolsUrl = "https://github.com/AlbertHoffpauir/FurysInventoryLedger#downloads"
FIL.COPY_SCENE    = "FurysInventoryLedgerCopy"
FIL.SUMMARY_SCENE = "FurysInventoryLedgerSummary"

-- Controls > Addon Keybinds (actions in Bindings.xml)
ZO_CreateStringId("SI_BINDING_NAME_FURYSINVENTORYLEDGER_SUMMARY", "Open/close the summary")
ZO_CreateStringId("SI_BINDING_NAME_FURYSINVENTORYLEDGER_COPY", "Open/close the copy window")
ZO_CreateStringId("SI_BINDING_NAME_FURYSINVENTORYLEDGER_BROWSER", "Open/close the inventory window")

local ACCOUNT_OWNER = "(Account)"
local ROW_MARKER    = "FIL|"     -- prefix on each saved export row, so the PowerShell exporter can find them
local PAGE_CHARS    = 28000      -- in-game copy window page size (the edit box tops out around 32k)
local HOUSE_DELAY_MS = 4000      -- give placed furniture time to load after zoning into a house
local STEP_MS = 500              -- 1.8.1: the login read does one part, then waits this long before the next
local FIRST_STEP_MS = 2000       -- and starts this long after the loading screen

local TAG = "|cA08CFF"   -- Fury Night violet (LibFury)
local function Msg(text, ...)
    FIL.Theme.Chat(zo_strformat(text, ...))   -- 1.6.4: the shared chat line (LibFury)
end
-- A line of chat help: no zo_strformat, so "<words>" and "|" style text shows as typed.
local function Help(text)
    FIL.Theme.Chat(text)
end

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

local function NewContainer(owner, location, container)
    dirty = true
    FIL.dataRev = (FIL.dataRev or 0) + 1   -- lets the tooltip index know it is out of date
    return { owner = owner, location = location, container = container, updated = GetTimeStamp(), items = {} }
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
local unpacked = setmetatable({}, { __mode = "k" })   -- container -> its items as tables, this session only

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

local function Store(tbl, key, cont)
    Seal(cont)
    if not SameContents(tbl[key], cont) then exportDirty = true end
    tbl[key] = cont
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

-- Reads a real bag into a container record.
local function ReadBag(cont, bagId, index)
    index = index or {}
    local function readSlot(slot)
        local link = GetItemLink(bagId, slot, LINK_STYLE_DEFAULT)
        if link ~= "" then
            local stack = GetSlotStackSize(bagId, slot)
            AddItem(cont, index, link, stack, IsItemBound(bagId, slot), IsItemStolen(bagId, slot))
        end
    end
    if bagId == BAG_VIRTUAL then
        local slot = GetNextVirtualBagSlotId(nil)
        while slot do
            readSlot(slot)
            slot = GetNextVirtualBagSlotId(slot)
        end
    else
        for slot = 0, GetBagSize(bagId) - 1 do
            readSlot(slot)
        end
    end
    return index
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
local function ScanCharacterBags()
    local name = charRec.name
    local c = NewContainer(name, "Character", "Backpack")
    ReadBag(c, BAG_BACKPACK)
    c.size, c.used = GetBagSize(BAG_BACKPACK), GetNumBagUsedSlots(BAG_BACKPACK)
    Store(charRec.containers, "backpack", c)

    c = NewContainer(name, "Character", "Equipped")
    ReadBag(c, BAG_WORN)
    Store(charRec.containers, "worn", c)

    if HasActiveCompanion() then
        local defId = GetActiveCompanionDefId()
        local compName = zo_strformat("<<1>>", GetCompanionName(defId))
        c = NewContainer(name, "Companion", compName .. " (equipped)")
        ReadBag(c, BAG_COMPANION_WORN)
        Store(charRec.containers, "companion_" .. defId, c)
    end
end

local function ScanBank()
    local c = NewContainer(ACCOUNT_OWNER, "Bank", "Bank")
    local index = ReadBag(c, BAG_BANK)
    ReadBag(c, BAG_SUBSCRIBER_BANK, index)
    c.size = GetBagUseableSize(BAG_BANK) + GetBagUseableSize(BAG_SUBSCRIBER_BANK)
    c.used = GetNumBagUsedSlots(BAG_BANK) + GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK)
    Store(acct.shared, "bank", c)
end

-- 2026.12.08.14: guild banks (opt-in, Inventory Ledger settings > Inventory window). Read when you
-- open one, kept in acct.guild by guild id, apart from what you own: the summary, Find, tooltips
-- and the Excel file never see them, only the inventory window does. A guild bank is the same for
-- every member, so a read on one account replaces the copy another account on this server made.
local function ScanGuildBank()
    local guildId = GetSelectedGuildBankId()
    if not guildId or guildId == 0 then return end
    local c = NewContainer(ACCOUNT_OWNER, "Guild Bank", zo_strformat("<<1>>", GetGuildName(guildId)))
    local index = {}
    local slot = GetNextGuildBankSlotId(nil)
    while slot do
        local link = GetItemLink(BAG_GUILDBANK, slot, LINK_STYLE_DEFAULT)
        if link ~= "" then AddItem(c, index, link, GetSlotStackSize(BAG_GUILDBANK, slot)) end
        slot = GetNextGuildBankSlotId(slot)
    end
    -- Same rule as house storage: never replace a saved copy with an empty read (not loaded yet).
    if #c.items == 0 then return end
    c.guildId = guildId
    Seal(c)
    local world = GetWorldName()
    for key, a in pairs(SV.accounts) do
        if a ~= acct and a.guild and key:find("(" .. world .. ")", 1, true) then a.guild[guildId] = nil end
    end
    acct.guild = acct.guild or {}
    acct.guild[guildId] = c
    if FIL.RefreshBrowser then FIL.RefreshBrowser() end
end

local GUILD_BANK_EVENTS = { EVENT_GUILD_BANK_ITEMS_READY, EVENT_GUILD_BANK_ITEM_ADDED,
                            EVENT_GUILD_BANK_ITEM_REMOVED, EVENT_GUILD_BANK_UPDATED_QUANTITY }
local GUILD_BANK_NAME = FIL.name .. "GuildBank"

-- Items moving in and out while it is open: one read half a second after the last change.
local function OnGuildBankChanged()
    EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
    EVENT_MANAGER:RegisterForUpdate(GUILD_BANK_NAME, 500, function()
        EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
        ScanGuildBank()
    end)
end

local function OnOpenGuildBank()
    for _, event in ipairs(GUILD_BANK_EVENTS) do
        EVENT_MANAGER:RegisterForEvent(GUILD_BANK_NAME, event, OnGuildBankChanged)
    end
    OnGuildBankChanged()   -- in case the game already has this guild's bank loaded
end

local function OnCloseGuildBank()
    for _, event in ipairs(GUILD_BANK_EVENTS) do EVENT_MANAGER:UnregisterForEvent(GUILD_BANK_NAME, event) end
    EVENT_MANAGER:UnregisterForUpdate(GUILD_BANK_NAME)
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
    FIL.dataRev = (FIL.dataRev or 0) + 1
    if FIL.RefreshBrowser then FIL.RefreshBrowser() end
end

function FIL.GuildBanksOn() return SV.settings.guildBanks == true end

local function ScanCraftBag()
    local c = NewContainer(ACCOUNT_OWNER, "Craft Bag", "Craft Bag")
    ReadBag(c, BAG_VIRTUAL)
    Store(acct.shared, "craftbag", c)
end

local function HouseBankBags()
    local bags = {}
    for bag = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do
        if IsHouseBankBag(bag) then bags[#bags + 1] = bag end
    end
    return bags
end

local function ScanStorageBag(bagId)
    if bagId == BAG_FURNITURE_VAULT then
        local c = NewContainer(ACCOUNT_OWNER, "Furniture Vault", "Furniture Vault")
        ReadBag(c, bagId)
        c.size, c.used = GetBagSize(bagId), GetNumBagUsedSlots(bagId)
        Store(acct.shared, "vault", c)
    elseif IsHouseBankBag(bagId) then
        local label = CollectibleLabel(GetCollectibleForBag(bagId))
        if label == "" then label = "Storage " .. (bagId - BAG_HOUSE_BANK_ONE + 1) end
        local c = NewContainer(ACCOUNT_OWNER, "House Storage", label)
        ReadBag(c, bagId)
        c.size, c.used = GetBagSize(bagId), GetNumBagUsedSlots(bagId)
        Store(acct.shared, "housebank_" .. bagId, c)
    end
end

-- House storage and the vault are only readable at certain times; never wipe a cache with an empty read.
local function ScanStorageIfReadable()
    if GetNumBagUsedSlots(BAG_FURNITURE_VAULT) > 0 then
        ScanStorageBag(BAG_FURNITURE_VAULT)
    end
    for _, bag in ipairs(HouseBankBags()) do
        if GetNumBagUsedSlots(bag) > 0 then ScanStorageBag(bag) end
    end
end

local function ScanPlacedFurniture()
    local houseId = GetCurrentZoneHouseId()
    if not houseId or houseId == 0 or not IsOwnerOfCurrentHouse() then return false end
    local houseName = CollectibleLabel(GetCollectibleIdForHouse(houseId))
    local c = NewContainer(ACCOUNT_OWNER, "Placed in House", houseName)
    local index = {}
    local count = 0
    local fid = GetNextPlacedHousingFurnitureId(nil)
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
        count = count + 1
        fid = GetNextPlacedHousingFurnitureId(fid)
    end
    Store(acct.shared, "house_" .. houseId, c)
    return true, houseName, count
end

local CURRENCIES = {
    CURT_MONEY, CURT_ALLIANCE_POINTS, CURT_TELVAR_STONES, CURT_WRIT_VOUCHERS,
    CURT_TRANSMUTE_CRYSTALS, CURT_UNDAUNTED_KEYS, CURT_SEALS, CURT_ARCHIVAL_FORTUNES,
    CURT_IMPERIAL_FRAGMENTS, CURT_STYLE_STONES, CURT_TOME_POINTS, CURT_TOME_TOKENS,
    CURT_TRADE_BARS, CURT_UNDAUNTED_CRESTS, CURT_CROWNS, CURT_CROWN_GEMS,
}

local function ScanCurrencies()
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
    Store(charRec.containers, "wallet", charC)
    Store(acct.shared, "bankwallet", bankC)
    Store(acct.shared, "acctwallet", acctC)
end

local function ScanEverythingReadable()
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
local function HasPending()
    return next(pending) ~= nil
end

local function FlushPending()
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Steps")
    if not HasPending() then return end
    if pending.char then ScanCharacterBags(); ScanCurrencies() end
    if pending.cur and not pending.char then ScanCurrencies() end
    if pending.bank then ScanBank() end
    if pending.craft then ScanCraftBag() end
    if pending.storage and openStorageBag then ScanStorageBag(openStorageBag) end
    if pending.storageAll then ScanStorageIfReadable() end
    if pending.house then ScanPlacedFurniture() end
    charRec.updated = GetTimeStamp()
    pending = {}
end

-- 1.8.1: the full read at login, in parts. One part (the bank, then your bags and wallet, then the
-- craft bag, then readable storage) every half second instead of all of it in one go. Anything
-- that needs the data before it is done (the summary, logout) reads the rest at once.
local STEP_ORDER = { "bank", "char", "craft", "storageAll" }

local function ReadOnePart()
    for _, what in ipairs(STEP_ORDER) do
        if pending[what] then
            pending[what] = nil
            if what == "bank" then ScanBank()
            elseif what == "char" then ScanCharacterBags(); ScanCurrencies(); pending.cur = nil
            elseif what == "craft" then ScanCraftBag()
            else ScanStorageIfReadable() end
            charRec.updated = GetTimeStamp()
            return
        end
    end
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Steps")
end

local function ReadInParts()
    for _, what in ipairs(STEP_ORDER) do pending[what] = true end
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Steps")
    EVENT_MANAGER:RegisterForUpdate(FIL.name .. "Steps", FIRST_STEP_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Steps")
        ReadOnePart()
        EVENT_MANAGER:RegisterForUpdate(FIL.name .. "Steps", STEP_MS, ReadOnePart)
    end)
end

-- Notes that something needs reading again. No reading here.
-- 2026.12.08.01: what changed is also read five minutes after the first change, out of combat,
-- not only on the way out of the game. Leaving by Alt+F4 or losing the connection never runs the
-- way-out step, and the changes of that session were then missing until that character logged in
-- again. One timer, armed by a change, gone again once it has run.
local QUIET_READ_MS = 5 * 60 * 1000
local quietArmed = false
local function QuietRead()
    if IsUnitInCombat("player") then return end   -- the timer stays and tries again in five minutes
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Quiet")
    quietArmed = false
    FlushPending()
end

local function Mark(what)
    pending[what] = true
    if not quietArmed then
        quietArmed = true
        EVENT_MANAGER:RegisterForUpdate(FIL.name .. "Quiet", QUIET_READ_MS, QuietRead)
    end
end

-- Placed furniture can only be read while you are in the house, so it still gets a short timer.
local function QueueHouse(delay)
    pending.house = true
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
    EVENT_MANAGER:RegisterForUpdate(FIL.name .. "Debounce", delay, function()
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
        if pending.house then
            pending.house = nil
            ScanPlacedFurniture()
        end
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
        ScanStorageBag(bankBag)
    else
        Mark("bank")
    end
end

local function OnCloseBank()
    if openStorageBag then
        ScanStorageBag(openStorageBag)
        openStorageBag = nil
        pending.storage = nil
    end
end

-- The full read happens once per login or reload. After that the item, bank and currency
-- events only note what changed, and it is read when it is needed (see FlushPending).
local firstActivation = true

local WARM_DELAY_MS = 20000   -- 1.8.18: after the login reading (ReadInParts)

local function OnPlayerActivated()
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
        -- 1.6.2: one line on a new install, like every Fury addon.
        if FIL.newInstall then
            FIL.Theme.Welcome(SV, "welcomeShown", "Welcome! Type /ledger for the summary of everything you own. A short Start here guide opens with it the first time. Everything starts turned off.")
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
        info.value   = GetItemLinkValue(link, false) or 0
        info.id      = GetItemLinkItemId(link)
    end
    infoCache[link] = info
    return info
end

-- 1.8.0: each container's rows are built once per session and kept until the container is
-- read again with different contents, so a later rebuild only redoes what changed.
local rowCache = setmetatable({}, { __mode = "k" })   -- container -> { acct, scanned, rows, lines }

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
                if gold and r[8] == "Currency" and r[5] == gold then
                    local copy = {}
                    for i = 1, #r do copy[i] = r[i] end
                    copy[6] = LibFury.MASK
                    r = copy
                end
                rows[#rows + 1] = r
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

-- The saved Excel list doubles the size of the saved file, so it is only kept when the
-- player asked for it: "Keep the Excel file ready" in the settings, or "Prepare the Excel file".
local exportPrepared = false

local function WantsExport()
    return SV.settings.autoExport or exportPrepared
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
    if needTotals then FIL.RecordSnapshot() end
    dirty = false
end

-- Runs at every loading screen. 1.8.1: no reading here at all, the game is busy loading. Only
-- furniture you just moved is read, because it can't be read once you have left the house.
-- Today's totals are written on the way out of the game (SaveBeforeExit).
local function OnDeactivated()
    if pending.house then
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
        pending.house = nil
        ScanPlacedFurniture()
    end
end

local RELOAD_TEXT = "<<1>> rows are ready for Excel. The game only writes them to your PC when the interface reloads or you log out.\n\nReload the interface now? You get a short loading screen. After it, run ExportToExcel.cmd from the Windows tools."
local function ReloadNow() ReloadUI("ingame") end
local function ReloadLater() Msg("The Excel list will be written the next time you log out or reload.") end

-- Builds the list for the Windows tools now, then offers to reload so the game writes it to disk.
function FIL.PrepareExport()
    FlushPending()
    local count = SaveExport()
    exportPrepared = true
    -- 1.6.4: the pop-up is the shared one (LibFury), the same in every Fury addon.
    FIL.Theme.Confirm("Fury's Inventory Ledger", zo_strformat(RELOAD_TEXT, ZO_CommaDelimitNumber(count)), "Reload now", ReloadNow, ReloadLater)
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
local ALL_FROM, ALL_TYPES = "Everything on this PC", "All item types"

local function ShowPage()
    local win = FurysInventoryLedgerWindow
    local edit = win:GetNamedChild("EditBg"):GetNamedChild("Edit")
    edit:SetText(pages[pageIndex] or "")
    win:GetNamedChild("PageLabel"):SetText(zo_strformat("Page <<1>> of <<2>>", pageIndex, math.max(#pages, 1)))
    win:GetNamedChild("Prev"):SetEnabled(pageIndex > 1)
    win:GetNamedChild("Next"):SetEnabled(pageIndex < #pages)
end

-- The "List" picker: everything, this account, one character, or one kind of place.
local function FromChoices()
    local key = FIL.accountKey
    local list = { { name = ALL_FROM }, { name = "This account", col = 1, value = key } }
    local names = {}
    for _, ch in pairs(acct.chars) do names[#names + 1] = ch.name end
    table.sort(names)
    for _, name in ipairs(names) do list[#list + 1] = { name = name, col = 2, value = name } end
    for _, loc in ipairs({ "Bank", "Craft Bag", "House Storage", "Furniture Vault", "Placed in House" }) do
        list[#list + 1] = { name = loc, col = 3, value = loc }
    end
    return list
end

local function RowsFrom(choice)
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
    local sepName = (SV.settings.sep == "comma") and "comma-separated" or "copied with tabs (the | marks are only on screen)"
    win:GetNamedChild("Info"):SetText(zo_strformat(
        (#pages > 1) and "<<1>> rows on <<3>> pages, <<2>>. On each page: Select All, Ctrl+C, paste into Excel under the last page."
            or "<<1>> rows, <<2>>. Click Select All, press Ctrl+C, then paste into Excel.",
        ZO_CommaDelimitNumber(rowCount), sepName, #pages))
    ShowPage()
end

-- The "Type" picker only offers item types that the chosen list really holds.
local function FillTypeCombo()
    local combo = ZO_ComboBox_ObjectFromContainer(FurysInventoryLedgerWindow:GetNamedChild("Type"))
    local seen, types = {}, {}
    for _, r in ipairs(RowsFrom(copyFrom)) do
        local t = r[8]
        if t ~= "" and not seen[t] then seen[t] = true; types[#types + 1] = t end
    end
    table.sort(types)
    if copyType and not seen[copyType] then copyType = nil end
    combo:SetSortsItems(false)
    combo:ClearItems()
    combo:AddItem(combo:CreateItemEntry(ALL_TYPES, function() FIL.PickCopyType(nil) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    for _, t in ipairs(types) do
        combo:AddItem(combo:CreateItemEntry(t, function() FIL.PickCopyType(t) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    combo:UpdateItems()
    combo:SetSelectedItemText(copyType or ALL_TYPES)
end

local function FillFromCombo()
    local combo = ZO_ComboBox_ObjectFromContainer(FurysInventoryLedgerWindow:GetNamedChild("From"))
    combo:SetSortsItems(false)
    combo:ClearItems()
    local still = false
    for _, choice in ipairs(FromChoices()) do
        if copyFrom and copyFrom.name == choice.name then copyFrom, still = choice, true end
        combo:AddItem(combo:CreateItemEntry(choice.name, function() FIL.PickCopyFrom(choice) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    if not still then copyFrom = nil end
    combo:UpdateItems()
    combo:SetSelectedItemText(copyFrom and copyFrom.name or ALL_FROM)
end

function FIL.PickCopyFrom(choice)
    copyFrom = choice
    FillTypeCombo()
    ApplyCopyFilter()
end

function FIL.PickCopyType(itemType)
    copyType = itemType
    ApplyCopyFilter()
end

function FIL.OpenWindow()
    FlushPending()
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
    copyBox:SetFont("$(ANTIQUE_FONT)|18|soft-shadow-thin")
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
-- Settings page (Settings > Addons > Fury's Inventory Ledger), LibAddonMenu-2.0
------------------------------------------------------------------------------
local settingsPanel

function FIL.SetBrowserDock(key, value)
    SV.settings.browserDock = SV.settings.browserDock or {}
    SV.settings.browserDock[key] = value or nil
    FIL.ApplyBrowserDock()
end

function FIL.SetAutoExport(value)
    SV.settings.autoExport = value
    if value then dirty = true; exportDirty = true end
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
        displayName = TAG .. FIL.title .. "|r",
        author = "Furyous",
        version = FIL.version,
        website = "https://www.esoui.com/downloads/info5099.html",
        slashCommand = "/ledgersettings",
        registerForRefresh = true,   -- 2026.12.08.05: switches that depend on another one, and box on/off names, update at once
    })
    local options = {
        { type = "description",
          text = "Every item you own in one list. /ledger opens the summary. New here? Start here walks you through the first setup. " ..
                 "Everything starts turned off. Each feature below sits in its own box: click a box to open it." },
        { type = "button", name = "Start here", width = "half",
          tooltip = "A short guide through the first setup: item tooltips, filling the list and getting it into Excel.\n(also /ledger start)",
          func = function() FIL.ShowWalkthrough() end },
        { type = "button", name = "Open the summary", width = "half",
          tooltip = "Opens the summary window. /ledger does the same, and you can bind a key under Controls > Addon Keybinds.",
          func = function() FIL.OpenSummary() end },

        { type = "header", name = "Copy window", tip = "The whole list as text to paste into Excel." },
        { type = "dropdown", name = "Separator",
          tooltip = "How columns are separated in the text you copy from the in-game copy window. Tab pastes straight into Excel columns (on screen the tabs are shown as | marks, which are not copied); comma makes CSV.",
          choices = { "Tab", "Comma" }, choicesValues = { "tab", "comma" },
          getFunc = function() return SV.settings.sep end,
          setFunc = function(value) SV.settings.sep = value end },
        { type = "button", name = "Open the copy window",
          tooltip = "Opens the whole list as text you can copy and paste into Excel. /ledger copy does the same.",
          func = function() FIL.OpenWindow() end },

        { type = "header", name = "Item tooltips", tip = "How many of an item you own, on its tooltip.",
          state = function() return SV.settings.tooltip == true end },
        { type = "checkbox", name = "Show what I own on item tooltips",
          tooltip = "Adds one line to item tooltips, for example: You own 412: Bank 200, Craft Bag 212. It counts every character and account the addon has read. Starts turned off.",
          getFunc = function() return SV.settings.tooltip end,
          setFunc = function(value) SV.settings.tooltip = value; FIL.HookTooltips() end },
        { type = "checkbox", name = "One line per place",
          tooltip = "Instead of one line, the tooltip lists each place on its own line, with a small icon for the kind of place (bag, worn, bank, craft bag, house) and its account. Up to 10 places. Starts turned off.",
          disabled = function() return not SV.settings.tooltip end,
          getFunc = function() return SV.settings.tooltipLines end,
          setFunc = function(value) SV.settings.tooltipLines = value end },

        -- 2026.12.08.04: the inventory window (Browser.lua), modeled on Inventory Insight.
        { type = "header", name = "Inventory window", tip = "Every item on every account, beside the bag, with filters.",
          state = function()
              for _, on in pairs(SV.settings.browserDock or {}) do if on then return true end end
              return false
          end },
        { type = "description",
          text = "A window with every item you own on every account read so far. Filter by account, place, item type, slot, weight, quality and trait. " ..
                 "Each filter takes several picks at once: Head and Shoulders, Heavy, Legendary shows heavy helms and shoulders of gold quality. " ..
                 "Hover a row for the item, double-click to link it in chat, right-click for more. /ledger window opens it on its own, or bind a key under Controls > Addon Keybinds." },
        { type = "checkbox", name = "Show beside the bag",
          tooltip = "The window opens on the left of your inventory. Starts turned off.",
          getFunc = function() return (SV.settings.browserDock or {}).bag end,
          setFunc = function(value) FIL.SetBrowserDock("bag", value) end },
        { type = "checkbox", name = "Show beside the bank",
          tooltip = "The window opens on the left of the bank. Starts turned off.",
          getFunc = function() return (SV.settings.browserDock or {}).bank end,
          setFunc = function(value) FIL.SetBrowserDock("bank", value) end },
        { type = "checkbox", name = "Show beside the guild bank",
          tooltip = "The window opens on the left of the guild bank. Starts turned off.",
          getFunc = function() return (SV.settings.browserDock or {}).guildBank end,
          setFunc = function(value) FIL.SetBrowserDock("guildBank", value) end },
        { type = "checkbox", name = "Show beside house storage",
          tooltip = "The window opens on the left of a storage coffer in your house. Starts turned off.",
          getFunc = function() return (SV.settings.browserDock or {}).houseBank end,
          setFunc = function(value) FIL.SetBrowserDock("houseBank", value) end },
        { type = "checkbox", name = "Read guild banks",
          tooltip = "Adds Guild banks to the window's Place list. A guild bank is read each time you open it (and again as items go in or out while it is open), so open each guild's bank once. Guild bank items stay apart from what you own: they get their own lines on item tooltips (when those are on), and the summary, Find and the Excel file leave them out. Starts turned off.",
          getFunc = function() return SV.settings.guildBanks end,
          setFunc = function(value) FIL.SetGuildBanks(value) end },
        { type = "button", name = "Open the window",
          tooltip = "Opens the window on its own. /ledger window does the same.",
          func = function() FIL.ToggleBrowser() end },
        { type = "button", name = "Reset place and size",
          tooltip = "Drag the window by its title to move it, and by its edges or corners to resize it, beside the bag and on its own alike. This puts it back beside the bag panel, and in the middle of the screen when open on its own, at the first size.",
          func = function() FIL.ResetBrowserSpot() end },

        { type = "header", name = "Scanning", tip = "Reading this character and your storage again." },
        { type = "button", name = "Rescan now",
          tooltip = "Reads this character, the bank, the craft bag and any house storage that can be read right now.",
          func = function()
              ScanEverythingReadable()
              Msg("Rescanned this character, bank, craft bag and readable storage.")
          end },
        { type = "description",
          text = "The addon reads the character you are on. Log in once on each character to add it. Open each storage coffer and the Furniture Vault once, and visit each house you own. " ..
                 "The summary lists what is still to read. /ledger forget <name> drops a deleted character." },

    }
    -- 1.8.3: the Command Center tiles' settings, when the Command Center is installed (CommandCenter.lua)
    if FIL.CommandCenterOptions then FIL.CommandCenterOptions(options) end
    -- 1.8.23: the Windows tools box (it was "Export to Excel (Windows)") sits last, after the tiles.
    local windowsTools = {
        { type = "header", name = "Windows tools", fixed = true, tip = "One spreadsheet file with every item, made with the separate Windows tools." },
        { type = "description",
          text = "For one spreadsheet file with every item: click Prepare the Excel file, then run ExportToExcel.cmd from the Windows tools. " ..
                 "The tools run outside the game, so ESOUI's rules keep them out of the addon download: they're a separate free zip. Unzip it into any folder." },
        { type = "button", name = "Prepare the Excel file",
          tooltip = "Builds the full list for the Windows tools, then asks before it reloads the interface so the game writes it to your PC.",
          func = function() FIL.PrepareExport() end },
        { type = "checkbox", name = "Keep the Excel file ready",
          tooltip = "On: when you log out or reload, the full list is saved again if anything you own changed, so the Windows tools always have it. This about doubles the size of the addon's saved file. Off: the list is only saved when you click Prepare the Excel file. Starts turned off on new installs.",
          getFunc = function() return SV.settings.autoExport end,
          setFunc = function(value) FIL.SetAutoExport(value) end },
        { type = "button", name = "Get the Windows tools",
          tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
          func = function() RequestOpenUnsafeURL(FIL.toolsUrl) end },
    }
    for _, option in ipairs(windowsTools) do options[#options + 1] = option end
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
    Msg("Scanned characters for <<1>>:", GetDisplayName())
    for id, ch in pairs(acct.chars) do
        seen[id] = true
        Msg("  <<1>> - <<2>>", ch.name, FIL.ShowTime(ch.updated))
    end
    local missing = {}
    for i = 1, GetNumCharacters() do
        local name, _, _, _, _, _, id = GetCharacterInfo(i)
        if not seen[id] then missing[#missing + 1] = zo_strformat("<<1>>", name) end
    end
    if #missing > 0 then
        Msg("Not scanned yet (log in once on each): <<1>>", table.concat(missing, ", "))
    else
        Msg("Every character on this account has been scanned.")
    end
end

local function Forget(name)
    local typed = zo_strtrim(name or "")
    name = typed:lower()
    if name == "" then Msg("Usage: /ledger forget <character name>") return end
    for id, ch in pairs(acct.chars) do
        if ch.name:lower() == name then
            if id == GetCurrentCharacterId() then Msg("Can't forget the character you're logged in on.") return end
            acct.chars[id] = nil
            dirty = true
            exportDirty = true
            Msg("Forgot <<1>>.", ch.name)
            return
        end
    end
    Msg("No scanned character named <<1>>. /ledger chars lists them.", typed)
end

------------------------------------------------------------------------------
-- Start here (1.6.2): one page on how the ledger works, the same window as every Fury addon.
------------------------------------------------------------------------------
local START = {
    { title = "1. Get your things on the list", lines = {
        "Log in on each character once. The ledger reads its bags, gear and wallet, the bank and the craft bag by itself, and again a moment after anything changes.",
        "Open and close each house storage coffer and the Furniture Vault once. Enter each house you own once to count the furniture placed there.",
        "The summary's Still to read section lists what is missing and how to add it. It disappears when nothing is left.",
    } },
    { title = "2. The summary", lines = {
        "Totals with the change since yesterday, every currency, where your things are, gold over time, space left, sets, split stacks and your most owned items.",
        "Type part of an item or set name in the Find box (top right) to see how many you own and where, on every character and account.",
    } },
    { title = "3. The inventory window", lines = {
        "A list of everything you own on every account, beside the bag or bank (turn it on in Inventory Ledger settings > Inventory window), or on its own with /ledger window or a key you bind.",
        "Filters take several picks at once: Ctrl+click type buttons, and tick more than one slot, weight, quality or trait. Hover a row for the item and where it is; double-click links it in chat; right-click for more.",
    } },
    { title = "4. Get it out of the game", lines = {
        "Export / Copy opens the whole list as text: Select All, Ctrl+C, paste into Excel, Google Sheets or anywhere else.",
        "For the full file, use Prepare the Excel file on the summary or in the settings (or /ledger export) and the free Windows tools (/ledger tools).",
    } },
    { title = "5. Settings", lines = {
        "The gear at the top right opens the settings. Everything that can be turned off starts turned off, such as the line on item tooltips and keeping the Excel file ready.",
        "Type /ledger help any time for every command.",
    } },
}

-- 1.8.22: this page is now "How the ledger works" (last step of Start here, /ledger guide).
function FIL.ShowStart()
    FIL.Theme.StartPage(FurysInventoryLedger_StartHere,
        FIL.title .. " v" .. FIL.version .. ": every item you own in one list, on every character and account.", START)
    FurysInventoryLedger_StartHereTitle:SetText("How the ledger works")
end

------------------------------------------------------------------------------
-- Start here (1.8.22): a first-time walkthrough with the real settings in it (LibFury, LIB 35).
-- It opens with the summary the first time on a new install; the Start here button on the
-- summary, the settings page and /ledger start bring it back.
------------------------------------------------------------------------------
local NOTE_FIRST = "This is a short guide to get you started. Every choice here is also in Inventory Ledger settings, where you'll find all the details."
local NOTE_EXCEL = "Only the basics here. The Copy window and Windows tools boxes in Inventory Ledger settings have the details."
local NOTE_LAST = "This guide only covered the basics. Everything else is in Inventory Ledger settings."
local walk

local function StepWelcome()
    return { title = "Welcome to Fury's Inventory Ledger", note = NOTE_FIRST,
        intro = "Let's find out what you actually own. The ledger lists every item on every character, in the bank, the craft bag, your houses and the Furniture Vault, plus your currencies. It needs nothing turned on. One extra is worth having; it is tagged suggested, and it stays off until you click it.",
        controls = {
            { type = "header", name = "Item tooltips" },
            { type = "checkbox", name = "Show what I own on item tooltips", suggested = true,
              tooltip = "Adds one line to item tooltips, for example: You own 412: Bank 200, Craft Bag 212. It counts every character and account the addon has read.",
              getFunc = function() return SV.settings.tooltip end,
              setFunc = function(value) SV.settings.tooltip = value; FIL.HookTooltips() end },
        } }
end

local function StepFill()
    local controls = {
        { type = "description", text = "1. Log in on each character once. The ledger reads its bags, gear and wallet, the bank and the craft bag by itself." },
        { type = "description", text = "2. Open and close each house storage coffer and the Furniture Vault once." },
        { type = "description", text = "3. Enter each house you own once to count the furniture placed there." },
        { type = "description", text = "The summary's Still to read section lists what is missing. It disappears when nothing is left." },
    }
    -- With Fury's Command Center: the bag and bank space tile's limit (CommandCenter.lua).
    if FIL.CommandCenterOptions then
        local cc = {}
        FIL.CommandCenterOptions(cc)
        for _, option in ipairs(cc) do
            if option.type == "slider" then
                controls[#controls + 1] = { type = "header", name = "Bag and bank space (Command Center tile)" }
                controls[#controls + 1] = option
            end
        end
    end
    return { title = "Fill the list", intro = "Nothing to click: the ledger reads as you play. A few things it can only read when you visit them.", controls = controls }
end

-- 1.8.23: how to use the summary, in four lines (the long version is "How the ledger works").
local function StepUse()
    local lines = {
        "1. /ledger opens the summary, or bind a key under Controls > Keybindings.",
        "2. Totals by item type, quality and place, your most owned items and every character. The Find box (top right) tells you how many of an item you own and where.",
        "3. Currencies show what changed since yesterday and over the last 7 days.",
        "4. Export / Copy opens the whole list as text: Select All, Ctrl+C, paste into Excel.",
        "5. The inventory window lists everything on every account with filters you can combine, beside the bag or on its own (/ledger window). Turn it on in Inventory Ledger settings > Inventory window.",
    }
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return { title = "How to use the summary", intro = "The summary is the ledger's main window.", controls = controls }
end

local function StepExcel()
    return { title = "Get it into Excel (optional)", note = NOTE_EXCEL,
        intro = "Export / Copy on the summary opens the whole list as text: Select All, Ctrl+C, paste into Excel. For one full file, the free Windows tools do it.",
        controls = {
            { type = "dropdown", name = "Separator",
              tooltip = "How columns are separated in the text you copy. Tab pastes straight into Excel columns; comma makes CSV.",
              choices = { "Tab", "Comma" }, choicesValues = { "tab", "comma" },
              getFunc = function() return SV.settings.sep end,
              setFunc = function(value) SV.settings.sep = value end },
            { type = "checkbox", name = "Keep the Excel file ready",
              tooltip = "On: when you log out or reload, the full list is saved again if anything you own changed, so the Windows tools always have it. This about doubles the size of the addon's saved file. Off: the list is only saved when you click Prepare the Excel file.",
              getFunc = function() return SV.settings.autoExport end,
              setFunc = function(value) FIL.SetAutoExport(value) end },
            { type = "button", name = "Get the Windows tools",
              tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
              func = function() RequestOpenUnsafeURL(FIL.toolsUrl) end },
        } }
end

local function StepDone()
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                return string.format("Item tooltips: %s. Copy separator: %s. Excel file kept ready: %s. Nothing here needs a reload.",
                    SV.settings.tooltip and "on" or "off", SV.settings.sep == "comma" and "comma" or "tab", SV.settings.autoExport and "on" or "off")
              end },
            { type = "button", name = "Open the summary", width = "half",
              tooltip = "Opens the summary of everything you own.\n(also /ledger, or a key you bind)",
              func = function() walk:Hide() FIL.OpenSummary() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Inventory Ledger settings, where every feature has its own box with all its details.",
              func = function() walk:Hide() FIL.OpenSettings() end },
            { type = "button", name = "How the ledger works", width = "half",
              tooltip = "One page on how the ledger works: what it lists, the summary and getting it out of the game.\n(also /ledger guide)",
              func = function() walk:Hide() FIL.ShowStart() end },
            { type = "description", text = "Start here, in the summary's title bar, brings this guide back at any time (also /ledger start)." },
        } }
end

function FIL.ShowWalkthrough()
    SV.walkthroughPending = nil
    if not walk then
        walk = FIL.Theme.SettingsWindow(nil, {
            title = "Fury's Inventory Ledger: Start here", version = FIL.version,
            steps = { StepWelcome(), StepFill(), StepUse(), StepExcel(), StepDone() },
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
        local ok, house, count = ScanPlacedFurniture()
        Msg("Rescanned this character, bank, craft bag and readable storage.")
        if ok then Msg("Counted <<1>> placed furniture in <<2>>.", count, house) end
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
            Msg("In-game copy will use <<1>> separators.", rest)
        else
            Msg("Usage: /ledger sep tab   or   /ledger sep comma")
        end
    else
        Help(FIL.title .. " v" .. FIL.version .. " commands:")
        Help("/ledger  open the summary")
        Help("/ledger start  the Start here guide: the first setup, one step at a time")
        Help("/ledger guide  how the ledger works, in one page")
        Help("/ledger find WORDS  where an item or set is, across every character and account")
        Help("/ledger window  the inventory window: every item on every account, with filters")
        Help("/ledger copy  open the copy window (Excel-ready)")
        Help("/ledger export  prepare the full Excel file for the Windows tools (asks before it reloads)")
        Help("/ledger scan  rescan everything readable right now")
        Help("/ledger chars  list scanned characters and who's still missing")
        Help("/ledger forget NAME  drop a deleted character")
        Help("/ledger sep tab, /ledger sep comma  separator for the copy window")
        Help("/ledger settings  open the settings (or the gear on either window)")
        Help("/ledger tools  get the Windows tools (Excel export) from GitHub")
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
FIL.FlushPending  = FlushPending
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
    SV.settings = SV.settings or { sep = "tab" }
    -- New in 1.5.0. Installs from before it always kept the Excel list, so they keep doing so;
    -- new installs start with it turned off.
    if SV.settings.autoExport == nil then SV.settings.autoExport = not newInstall end
    -- 1.8.22: the Start here walkthrough opens with the summary the first time, on a new install only.
    if newInstall then SV.walkthroughPending = true end
    -- A list prepared by hand is dropped a day later, so it does not stay in the file for good.
    if not SV.settings.autoExport and SV.export and GetTimeStamp() - (SV.exportBuilt or 0) > 86400 then
        SV.export, SV.exportBuilt = nil, nil
    end
    SV.accounts = SV.accounts or {}
    -- No saved Excel list yet: build one at the next logout if it is wanted.
    exportDirty = (SV.export == nil)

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
    ZO_PreHook("Logout", function() SaveBeforeExit() end)
    ZO_PreHook("Quit", function() SaveBeforeExit() end)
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
    T.SetTitle(FurysInventoryLedgerWindow, FIL.title .. " - Export / Copy", FIL.version)
    T.SetTitle(FurysInventoryLedgerSummary, FIL.title, FIL.version)
    T.StartButton(FurysInventoryLedgerSummary, FIL.ShowWalkthrough,
        "New here? A short guide through the first setup: item tooltips, filling the list and getting it into Excel.\n(also /ledger start)")
    T.CloseTip(FurysInventoryLedgerWindow:GetNamedChild("Close"))
    T.CloseTip(FurysInventoryLedgerSummary:GetNamedChild("Close"))
    -- The other Fury addons, one click each, in the title bar (LibFury).
    T.TitleIcons(FurysInventoryLedgerSummary, FurysInventoryLedgerSummary:GetNamedChild("Settings"))

    FIL.HookTooltips()
    FurysInventoryLedgerSummary:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetDefaultText("Find an item or set")

    FIL.Theme.Slash(Slash, "/furyledger", "/ledger")   -- 2026.12.08.01: /ledger only when it is free
    BuildSettings()
    FIL.newInstall = newInstall
end

EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_ADD_ON_LOADED, OnLoaded)
