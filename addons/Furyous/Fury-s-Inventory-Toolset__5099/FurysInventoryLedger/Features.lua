-- Fury's Inventory Toolset - find, split stacks, sets and the tooltip line
-- Everything here reads the saved containers through FIL.Items and never changes them.

local FIL = FurysInventoryLedger

local WALLETS = { ["Wallet"] = true, ["Bank Wallet"] = true, ["Account Wallet"] = true }

-- The saved place names stay in English in the saved data and the exports (they are keys);
-- this gives the player's language for the screen. Names it doesn't know (houses, coffers) pass through.
local PLACE_IDS = {
    -- 2026.12.20: the game's own words where it has them (SI_...)
    ["Character"] = SI_CURRENCYLOCATION0, ["Companion"] = SI_COMPANION_MENU_ROOT_TITLE,
    ["Bank"] = SI_BAG2, ["Craft Bag"] = SI_GAMEPAD_INVENTORY_CRAFT_BAG_HEADER,
    ["House Storage"] = SI_HOUSINGFURNITURELOCATIONFILTER8, ["Furniture Vault"] = SI_FURYSINVENTORYLEDGER_FURNITURE_VAULT,
    ["Placed in House"] = SI_FURYSINVENTORYLEDGER_LOC_PLACED_IN_HOUSE,
}
function FIL.PlaceText(name)
    local id = PLACE_IDS[name]
    if id then return GetString(id) end
    return name
end

-- Short name for the place a container is: "Bank", "Vexating", "Vexating (worn)", a coffer or house name.
local function PlaceLabel(cont)
    if cont.owner == FIL.ACCOUNT_OWNER then
        if cont.location == "Guild Bank" then return string.format(GetString(SI_FURYSINVENTORYLEDGER_GUILD_BANK_NAMED), cont.container) end
        if cont.location == "Placed in House" then
            -- 2026.12.08.08: the game's own house name only; the saved "Nickname (House)" is too long to read
            return string.format(GetString(SI_FURYSINVENTORYLEDGER_HOUSE_PLACED), cont.container:match("%(([^()]+)%)$") or cont.container)
        end
        return FIL.PlaceText(cont.container)
    end
    if cont.container == "Backpack" or cont.container == "Wallet" then return cont.owner end
    if cont.container == "Equipped" then return string.format(GetString(SI_FURYSINVENTORYLEDGER_CHARACTER_WORN), cont.owner) end
    return cont.owner .. ": " .. cont.container
end
FIL.PlaceLabel = PlaceLabel

-- 2026.12.08.04: what kind of place a container is, for the inventory window's Place filter and the
-- tooltip's one-line-per-place option. nil for wallets (currencies, never items).
local function PlaceKind(cont)
    local loc, name = cont.location, cont.container
    if WALLETS[name] then return nil end
    if loc == "Character" then return name == "Equipped" and "worn" or "bag" end
    if loc == "Companion" then return "companion" end
    if loc == "Bank" then return "bank" end
    if loc == "Craft Bag" then return "craft" end
    if loc == "House Storage" then return "storage" end
    if loc == "Furniture Vault" then return "vault" end
    if loc == "Placed in House" then return "placed" end
    if loc == "Guild Bank" then return "guildbank" end
    return nil
end
FIL.PlaceKind = PlaceKind

-- Calls fn(cont, accountKey) for every saved container; this account only unless allAccounts.
-- 2026.12.08.14: withGuild adds the guild banks read on each account (only the inventory window asks).
local function EachContainer(fn, allAccounts, withGuild)
    -- 1.8.1: changes are only noted while you play; read them now, before anything is shown.
    if FIL.HasPending() then FIL.FlushPending() end
    for acctKey, a in pairs(FIL.GetAllAccounts()) do
        -- 1.8.20: hidden accounts are left out in Stealth mode (LibFury)
        if (allAccounts or acctKey == FIL.accountKey) and not FIL.Theme.HiddenAccount(acctKey) then
            for _, ch in pairs(a.chars) do
                for _, cont in pairs(ch.containers) do fn(cont, acctKey) end
            end
            for _, cont in pairs(a.shared) do fn(cont, acctKey) end
            if withGuild then
                for _, cont in pairs(a.guild or {}) do fn(cont, acctKey) end
            end
        end
    end
end
FIL.EachContainer = EachContainer

-- "@Name: " in front of places that belong to another account on this PC.
local function AccountPrefix(acctKey)
    if acctKey == FIL.accountKey then return "" end
    return (acctKey:match("^(%S+)") or acctKey) .. ": "
end
FIL.AccountPrefix = AccountPrefix

-- Adds qty at a place to an entry that keeps its places in first-seen order.
local function AddPlace(entry, label, qty, kind, acctKey)
    entry.qty = entry.qty + qty
    local p = entry.byLabel[label]
    if not p then
        p = { label = label, qty = 0, kind = kind, acct = acctKey }
        entry.byLabel[label] = p
        entry.places[#entry.places + 1] = p
    end
    p.qty = p.qty + qty
end

local function NewEntry(name, kind)
    return { name = name, kind = kind or "", qty = 0, places = {}, byLabel = {} }
end

-- "Bank 200, Craft Bag 212", biggest first, cut after maxPlaces.
local function PlacesText(entry, maxPlaces)
    table.sort(entry.places, function(a, b)
        if a.qty ~= b.qty then return a.qty > b.qty end
        return a.label < b.label
    end)
    local parts = {}
    for i, p in ipairs(entry.places) do
        if maxPlaces and i > maxPlaces then
            parts[#parts + 1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MORE), #entry.places - maxPlaces)
            break
        end
        parts[#parts + 1] = p.label .. " " .. LibFury.Num(p.qty)
    end
    return table.concat(parts, ", ")
end
FIL.PlacesText = PlacesText

-- 2026.12.21.07 (one-product review, C1): where copies of items are, for another Fury addon (Fury's
-- Armory Toolset asks for a build's missing pieces). ids = { [item id] = true }; the answer is
-- { [item id] = "Name, Chest" } with up to two places on this account. This character's own bag,
-- worn gear and the bank are left out: the asker has just looked there. Kept for 10 seconds.
local whereCache, whereAt = {}, 0
function FIL.WhereIds(ids)
    local now = GetGameTimeMilliseconds()
    if now - whereAt > 10000 then whereCache, whereAt = {}, now end
    local need = false
    for id in pairs(ids) do
        if whereCache[id] == nil then need = true end
    end
    if need then
        local me = zo_strformat("<<1>>", GetUnitName("player"))
        local found = {}
        EachContainer(function(cont)
            if cont.location == "Bank" or (cont.location == "Character" and cont.owner == me) then return end
            local label
            for _, it in ipairs(FIL.Items(cont)) do
                local id = it.l and tonumber(string.match(it.l, ":item:(%d+)"))
                if id and ids[id] and whereCache[id] == nil then
                    label = label or PlaceLabel(cont)
                    local places = found[id]
                    if not places then
                        places = {}
                        found[id] = places
                    end
                    if not places[label] then
                        places[label] = true
                        places[#places + 1] = label
                    end
                end
            end
        end)
        for id in pairs(ids) do
            if whereCache[id] == nil then
                local places = found[id]
                whereCache[id] = places and table.concat(places, ", ", 1, zo_min(#places, 2)) or false
            end
        end
    end
    local out = {}
    for id in pairs(ids) do
        if whereCache[id] then out[id] = whereCache[id] end
    end
    return out
end

local function ByQtyThenName(a, b)
    if a.qty ~= b.qty then return a.qty > b.qty end
    return a.name < b.name
end

------------------------------------------------------------------------------
-- Find: every item or currency whose name, or set name, holds the words. All accounts.
------------------------------------------------------------------------------
function FIL.Find(text)
    local needle = zo_strlower(zo_strtrim(text or ""))
    local found, list = {}, {}
    if needle == "" then return list end
    -- 1.8.21: in Stealth mode (LibFury) with gold hidden, Find leaves gold out
    local hideGold = LibFury:HidesGold() and zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false))
    EachContainer(function(cont, acctKey)
        local label
        for _, it in ipairs(FIL.Items(cont)) do
            local name, kind
            if hideGold and it.cur and it.n == hideGold then
                -- left out
            elseif it.l then
                local info = FIL.LinkInfo(it.l)
                name = info.name
                kind = (info.set and info.set ~= "") and info.set or info.itype
            else
                name, kind = it.n, it.cur and "Currency" or "Furniture"
            end
            name, kind = name or "", kind or ""
            if zo_strlower(name):find(needle, 1, true) or zo_strlower(kind):find(needle, 1, true) then
                local key = name .. "\1" .. kind
                local entry = found[key]
                if not entry then
                    entry = NewEntry(name, kind)
                    found[key] = entry
                    list[#list + 1] = entry
                end
                label = label or (AccountPrefix(acctKey) .. PlaceLabel(cont))
                AddPlace(entry, label, it.q)
            end
        end
    end, true)
    table.sort(list, ByQtyThenName)
    return list
end

local CHAT_ROWS = 12

function FIL.FindToChat(text)
    text = zo_strtrim(text or "")
    if text == "" then
        FIL.Msg(GetString(SI_FURYSINVENTORYLEDGER_USAGE_FLEDGER_FIND_PART_OF_AN))
        return
    end
    local list = FIL.Find(text)
    if #list == 0 then
        FIL.Msg(GetString(SI_FURYSINVENTORYLEDGER_NOTHING_YOU_OWN_MATCHES_PLACES_NOT), text)
        return
    end
    local total = 0
    for _, entry in ipairs(list) do total = total + entry.qty end
    FIL.Msg(GetString(SI_FURYSINVENTORYLEDGER_MATCHES_ITEMS_FOR), #list, LibFury.Num(total), text)
    for i, entry in ipairs(list) do
        if i > CHAT_ROWS then
            FIL.Msg(GetString(SI_FURYSINVENTORYLEDGER_AND_MORE_THE_FIND_BOX_ON), #list - CHAT_ROWS)
            break
        end
        FIL.Msg(GetString(SI_FURYSINVENTORYLEDGER_X), entry.name, LibFury.Num(entry.qty), PlacesText(entry, 5))
    end
end

------------------------------------------------------------------------------
-- Split stacks: the same stackable item sitting in two or more places on this account.
------------------------------------------------------------------------------
function FIL.SplitStacks()
    local found, list = {}, {}
    EachContainer(function(cont)
        if cont.container == "Equipped" or cont.location == "Companion" or cont.location == "Placed in House"
            or WALLETS[cont.container] then return end
        local label = PlaceLabel(cont)
        for _, it in ipairs(FIL.Items(cont)) do
            if it.l and IsItemLinkStackable(it.l) then
                local key = it.l .. (it.b and "#b" or "") .. (it.s and "#s" or "")
                local entry = found[key]
                if not entry then
                    entry = NewEntry(FIL.LinkInfo(it.l).name or "", "")
                    found[key] = entry
                end
                AddPlace(entry, label, it.q)
            end
        end
    end, false)
    for _, entry in pairs(found) do
        if #entry.places > 1 then list[#list + 1] = entry end
    end
    table.sort(list, function(a, b)
        if #a.places ~= #b.places then return #a.places > #b.places end
        return ByQtyThenName(a, b)
    end)
    return list
end

------------------------------------------------------------------------------
-- Sets: how many pieces of each set this account owns, and who holds them.
------------------------------------------------------------------------------
function FIL.Sets()
    local found, list = {}, {}
    EachContainer(function(cont)
        local label = PlaceLabel(cont)
        for _, it in ipairs(FIL.Items(cont)) do
            local info = it.l and FIL.LinkInfo(it.l)
            if info and info.set and info.set ~= "" then
                local entry = found[info.set]
                if not entry then
                    entry = NewEntry(info.set, "")
                    found[info.set] = entry
                    list[#list + 1] = entry
                end
                AddPlace(entry, label, it.q)
            end
        end
    end, false)
    table.sort(list, ByQtyThenName)
    return list
end

------------------------------------------------------------------------------
-- Tooltip line (a setting, starts turned off): "You own 412: Bank 200, Craft Bag 212".
------------------------------------------------------------------------------
-- 2026.12.13.01: no index of everything any more. Each saved container gets a small list of its
-- own (item ID -> how many), made once and kept for as long as that container is; a tooltip asks
-- every container for the one item it shows. Before, the first tooltip after any change to a
-- bag, the wallet or a guild bank read the bags again and rebuilt one index of every item on
-- every account, all inside that tooltip.
local function ItemIdOf(link)
    return link and link:match("^|H%d:item:(%d+)")
end

-- 2026.12.13.12: a plain table kept in FurysInventoryLedger.lua (it was a weak table here); a
-- container's list is dropped there when the container is replaced.
local idLists = FIL.idLists   -- container -> { [item ID] = quantity }

local function IdList(cont)
    local list = idLists[cont]
    if not list then
        list = {}
        for _, it in ipairs(FIL.Items(cont)) do
            local id = ItemIdOf(it.l)
            if id then list[id] = (list[id] or 0) + it.q end
        end
        idLists[cont] = list
    end
    return list
end

-- Every saved container on every account, guild banks too when they are read. Reads nothing.
local function EachStored(fn)
    local withGuild = FIL.GuildBanksOn()
    for acctKey, a in pairs(FIL.GetAllAccounts()) do
        if not FIL.Theme.HiddenAccount(acctKey) then
            for _, ch in pairs(a.chars) do
                for _, cont in pairs(ch.containers) do fn(cont, acctKey) end
            end
            for _, cont in pairs(a.shared) do fn(cont, acctKey) end
            if withGuild then
                for _, cont in pairs(a.guild or {}) do fn(cont, acctKey) end
            end
        end
    end
end

-- Where one item is, or nil when you own none. Something changed since the last reading: it is
-- read a moment later, in parts (FIL.FlushSoon), and this tooltip shows what was known.
local function OwnedEntry(id)
    if FIL.HasPending() then FIL.FlushSoon() end
    local entry
    EachStored(function(cont, acctKey)
        local qty = IdList(cont)[id]
        if qty then
            entry = entry or NewEntry("", "")
            local kind = PlaceKind(cont)
            if kind == "guildbank" then
                -- 2026.12.08.15: guild banks (with Read guild banks on) get their own line, no
                -- @name, and stay out of "You own"
                AddPlace(entry, PlaceLabel(cont), qty, kind, nil)
                entry.qty = entry.qty - qty
            else
                AddPlace(entry, AccountPrefix(acctKey) .. PlaceLabel(cont), qty, kind, acctKey)
            end
        end
    end)
    return entry
end
FIL.OwnedEntry = OwnedEntry

-- 2026.12.08.22: made ahead after login (FurysInventoryLedger.lua, after the Summary's rows), a
-- little each frame and never in combat, so the first item tooltip doesn't pay for all of it.
-- 2026.12.13.01: what is made ahead is each container's own small list.
-- 2026.12.13.12: through LibAsync, one container per step (it was two a frame on a timer of
-- its own, which kept running if a step failed).
local warmOwnedTask = LibAsync:Create("FurysInventoryLedgerWarmOwned")
local WARM_COMBAT_WAIT_MS = 1000
function FIL.WarmOwned()
    if not FIL.TooltipWanted() then return end
    local todo = {}
    EachStored(function(cont) todo[#todo + 1] = cont end)
    local i = 0
    local function Step(task)
        if IsUnitInCombat("player") then
            task:Delay(WARM_COMBAT_WAIT_MS, Step)
            return false
        end
        i = i + 1
        local cont = todo[i]
        if not cont then return false end
        IdList(cont)
        return true
    end
    warmOwnedTask:Call(Step)
end

local KIND_ICON = {
    bag       = "EsoUI/Art/Tooltips/icon_bag.dds",
    worn      = "EsoUI/Art/Inventory/inventory_tabIcon_armor_up.dds",
    companion = "EsoUI/Art/Inventory/inventory_tabIcon_companion_up.dds",
    bank      = "EsoUI/Art/Bank/bank_tabIcon_withdraw_up.dds",
    craft     = "EsoUI/Art/Inventory/inventory_tabIcon_Craftbag_up.dds",
    storage   = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds",
    vault     = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds",
    placed    = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds",
    guildbank = "EsoUI/Art/Guild/History/guildHistory_bankItem_up.dds",
}
FIL.KIND_ICON = KIND_ICON
local TIP_FONT = LibFury.FONT_16
local TIP_MAX_PLACES = 10

local function AddOwnedLine(tooltip, link)
    if not FIL.TooltipWanted() then return end
    local id = ItemIdOf(link)
    local entry = id and OwnedEntry(id)
    if not entry then return end
    local r, g, b = FIL.Theme.VIOLET:UnpackRGB()
    if not FIL.GetSettings().tooltipLines then
        if entry.qty > 0 then
            tooltip:AddLine(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_YOU_OWN), LibFury.Num(entry.qty), PlacesText(entry, 6)), TIP_FONT, r, g, b)
        else
            tooltip:AddLine(string.format(GetString(SI_FURYSINVENTORYLEDGER_IN_GUILD_BANKS_PLACES), PlacesText(entry, 6)), TIP_FONT, r, g, b)
        end
        return
    end
    -- One line per place, biggest first (PlacesText sorts entry.places).
    PlacesText(entry)
    local accounts, n = {}, 0
    for _, p in ipairs(entry.places) do
        if p.acct and not accounts[p.acct] then accounts[p.acct] = true; n = n + 1 end
    end
    local head = n > 1 and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_YOU_OWN_ON_ACCOUNTS), LibFury.Num(entry.qty), n)
        or zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_YOU_OWN_2), LibFury.Num(entry.qty))
    if entry.qty == 0 then head = GetString(SI_FURYSINVENTORYLEDGER_IN_GUILD_BANKS_2) end
    tooltip:AddLine(head, TIP_FONT, r, g, b)
    for i, p in ipairs(entry.places) do
        if i > TIP_MAX_PLACES then
            tooltip:AddLine(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_AND_MORE_PLACES), #entry.places - TIP_MAX_PLACES), TIP_FONT, r, g, b)
            break
        end
        local icon = KIND_ICON[p.kind]
        local text = p.label .. " x " .. LibFury.Num(p.qty)
        if icon then text = zo_iconFormat(icon, 20, 20) .. " " .. text end
        tooltip:AddLine(text, TIP_FONT, r, g, b)
    end
end

-- 1.8.15: hooked the first time the tooltip line is turned on, not at every login. A hook
-- can't be taken off again, so after that AddOwnedLine checks the switch first.
local hooked = false
function FIL.HookTooltips()
    if hooked or not FIL.TooltipWanted() then return end
    hooked = true
    ZO_PostHook(ItemTooltip, "SetBagItem", function(tooltip, bagId, slot) AddOwnedLine(tooltip, GetItemLink(bagId, slot)) end)
    ZO_PostHook(ItemTooltip, "SetWornItem", function(tooltip, slot, bagId) AddOwnedLine(tooltip, GetItemLink(bagId or BAG_WORN, slot)) end)
    ZO_PostHook(ItemTooltip, "SetLootItem", function(tooltip, lootId) AddOwnedLine(tooltip, GetLootItemLink(lootId)) end)
    ZO_PostHook(ItemTooltip, "SetStoreItem", function(tooltip, index) AddOwnedLine(tooltip, GetStoreItemLink(index)) end)
    ZO_PostHook(ItemTooltip, "SetTradingHouseItem", function(tooltip, index) AddOwnedLine(tooltip, GetTradingHouseSearchResultItemLink(index)) end)
    ZO_PostHook(ItemTooltip, "SetLink", function(tooltip, link) AddOwnedLine(tooltip, link) end)
    ZO_PostHook(PopupTooltip, "SetLink", function(tooltip, link) AddOwnedLine(tooltip, link) end)
end
