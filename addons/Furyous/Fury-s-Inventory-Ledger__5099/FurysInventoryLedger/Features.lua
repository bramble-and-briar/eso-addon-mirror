-- Fury's Inventory Ledger - find, split stacks, sets and the tooltip line
-- Everything here reads the saved containers through FIL.Items and never changes them.

local FIL = FurysInventoryLedger

local WALLETS = { ["Wallet"] = true, ["Bank Wallet"] = true, ["Account Wallet"] = true }

-- Short name for the place a container is: "Bank", "Vexating", "Vexating (worn)", a coffer or house name.
local function PlaceLabel(cont)
    if cont.owner == FIL.ACCOUNT_OWNER then
        if cont.location == "Guild Bank" then return cont.container .. " (guild bank)" end
        if cont.location == "Placed in House" then
            -- 2026.12.08.08: the game's own house name only; the saved "Nickname (House)" is too long to read
            return (cont.container:match("%(([^()]+)%)$") or cont.container) .. " (placed)"
        end
        return cont.container
    end
    if cont.container == "Backpack" or cont.container == "Wallet" then return cont.owner end
    if cont.container == "Equipped" then return cont.owner .. " (worn)" end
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
            parts[#parts + 1] = zo_strformat("+<<1>> more", #entry.places - maxPlaces)
            break
        end
        parts[#parts + 1] = p.label .. " " .. ZO_CommaDelimitNumber(p.qty)
    end
    return table.concat(parts, ", ")
end
FIL.PlacesText = PlacesText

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
        FIL.Msg("Usage: /ledger find <part of an item or set name>")
        return
    end
    local list = FIL.Find(text)
    if #list == 0 then
        FIL.Msg("Nothing you own matches <<1>>. Places not read yet are listed under Still to read on the summary.", text)
        return
    end
    local total = 0
    for _, entry in ipairs(list) do total = total + entry.qty end
    FIL.Msg("<<1>> matches, <<2>> items for <<3>>:", #list, ZO_CommaDelimitNumber(total), text)
    for i, entry in ipairs(list) do
        if i > CHAT_ROWS then
            FIL.Msg("  and <<1>> more. The Find box on the summary (/ledger) shows them all.", #list - CHAT_ROWS)
            break
        end
        FIL.Msg("  <<1>> x<<2>>: <<3>>", entry.name, ZO_CommaDelimitNumber(entry.qty), PlacesText(entry, 5))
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
-- The index is keyed by item ID, built on first use and again only after something was read.
------------------------------------------------------------------------------
local owned, ownedRev

local function ItemIdOf(link)
    return link and link:match("^|H%d:item:(%d+)")
end

-- One container's items into an index keyed by item ID (OwnedIndex and FIL.WarmOwned).
local function AddToIndex(index, cont, acctKey)
    local label
    local kind = PlaceKind(cont)
    for _, it in ipairs(FIL.Items(cont)) do
        local id = ItemIdOf(it.l)
        if id then
            local entry = index[id]
            if not entry then
                entry = NewEntry("", "")
                index[id] = entry
            end
            if kind == "guildbank" then
                -- 2026.12.08.15: guild banks (with Read guild banks on) get their own line, no
                -- @name, and stay out of "You own"
                label = label or PlaceLabel(cont)
                AddPlace(entry, label, it.q, kind, nil)
                entry.qty = entry.qty - it.q
            else
                label = label or (AccountPrefix(acctKey) .. PlaceLabel(cont))
                AddPlace(entry, label, it.q, kind, acctKey)
            end
        end
    end
end

local function OwnedIndex()
    -- 1.8.6: read what changed since the last look first (loot, a sale, a deposit). Before, the
    -- line kept showing the old count until the summary was opened or you logged out. Nothing is
    -- read when nothing changed, and this only runs with the tooltip line turned on.
    if FIL.HasPending() then FIL.FlushPending() end
    if owned and ownedRev == FIL.dataRev then return owned end
    owned, ownedRev = {}, FIL.dataRev
    EachContainer(function(cont, acctKey) AddToIndex(owned, cont, acctKey) end, true, FIL.GuildBanksOn())
    return owned
end

-- 2026.12.08.22: the index is made ahead after login, two containers a frame and never in
-- combat, so the first item tooltip doesn't freeze the game while it is made (about 0.1 s with
-- ten accounts). Only with the tooltip line turned on. If anything changes while it is being
-- made, it stops and the first tooltip makes it as before.
local WARM_OWNED = "FurysInventoryLedgerWarmOwned"
local WARM_OWNED_PER_FRAME = 2
function FIL.WarmOwned()
    if not FIL.TooltipWanted() then return end
    if FIL.HasPending() then FIL.FlushPending() end
    if owned and ownedRev == FIL.dataRev then return end
    local todo = {}
    EachContainer(function(cont, acctKey) todo[#todo + 1] = { cont, acctKey } end, true, FIL.GuildBanksOn())
    local index, rev, i = {}, FIL.dataRev, 0
    EVENT_MANAGER:RegisterForUpdate(WARM_OWNED, 0, function()
        if IsUnitInCombat("player") then return end
        if FIL.dataRev ~= rev then
            EVENT_MANAGER:UnregisterForUpdate(WARM_OWNED)
            return
        end
        for _ = 1, WARM_OWNED_PER_FRAME do
            i = i + 1
            local job = todo[i]
            if not job then
                owned, ownedRev = index, rev
                EVENT_MANAGER:UnregisterForUpdate(WARM_OWNED)
                return
            end
            AddToIndex(index, job[1], job[2])
        end
    end)
end

-- 2026.12.08.04: a small game icon in front of each place on the one-line-per-place tooltip, so
-- the kind of place shows by its picture and its name, never by color alone.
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
local TIP_FONT = "$(ANTIQUE_FONT)|16|soft-shadow-thin"
local TIP_MAX_PLACES = 10

local function AddOwnedLine(tooltip, link)
    if not FIL.TooltipWanted() then return end
    local id = ItemIdOf(link)
    local entry = id and OwnedIndex()[id]
    if not entry then return end
    local r, g, b = FIL.Theme.VIOLET:UnpackRGB()
    if not FIL.GetSettings().tooltipLines then
        if entry.qty > 0 then
            tooltip:AddLine(zo_strformat("You own <<1>>: <<2>>", ZO_CommaDelimitNumber(entry.qty), PlacesText(entry, 6)), TIP_FONT, r, g, b)
        else
            tooltip:AddLine("In guild banks: " .. PlacesText(entry, 6), TIP_FONT, r, g, b)
        end
        return
    end
    -- One line per place, biggest first (PlacesText sorts entry.places).
    PlacesText(entry)
    local accounts, n = {}, 0
    for _, p in ipairs(entry.places) do
        if p.acct and not accounts[p.acct] then accounts[p.acct] = true; n = n + 1 end
    end
    local head = n > 1 and zo_strformat("You own <<1>> on <<2>> accounts", ZO_CommaDelimitNumber(entry.qty), n)
        or zo_strformat("You own <<1>>", ZO_CommaDelimitNumber(entry.qty))
    if entry.qty == 0 then head = "In guild banks" end
    tooltip:AddLine(head, TIP_FONT, r, g, b)
    for i, p in ipairs(entry.places) do
        if i > TIP_MAX_PLACES then
            tooltip:AddLine(zo_strformat("and <<1>> more places", #entry.places - TIP_MAX_PLACES), TIP_FONT, r, g, b)
            break
        end
        local icon = KIND_ICON[p.kind]
        local text = p.label .. " x " .. ZO_CommaDelimitNumber(p.qty)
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
