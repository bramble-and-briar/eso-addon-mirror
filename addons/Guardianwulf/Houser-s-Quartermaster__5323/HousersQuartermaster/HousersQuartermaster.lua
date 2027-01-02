-- Houser's Quartermaster 1.1.1
-- Step 1: one-press "stow" from the backpack into the open storage chest,
-- bound furnishings first. Items move only after a button press.

HousersQuartermaster = {}
local HQ = HousersQuartermaster
HQ.name = "HousersQuartermaster"

local TICK_MS = 100        -- one check per tick, so never more than 10 moves a second
local TIMEOUT_MS = 3000    -- how long to wait for the game to confirm a move
local HOUSE_BAGS = {
    BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TWO, BAG_HOUSE_BANK_THREE, BAG_HOUSE_BANK_FOUR,
    BAG_HOUSE_BANK_FIVE, BAG_HOUSE_BANK_SIX, BAG_HOUSE_BANK_SEVEN, BAG_HOUSE_BANK_EIGHT,
    BAG_HOUSE_BANK_NINE, BAG_HOUSE_BANK_TEN,
}

HQ.HOUSE_BAGS = HOUSE_BAGS

local defaults = { chests = {}, storehouses = {}, addressBy = {}, catalogue = {}, locked = {} }  -- chests[bagId] = { furnishings = bool, boundOnly = bool }

-- ---------------------------------------------------------------- helpers

local function Title() return HQ.Title() end   -- see Lines.lua

local function Plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

HQ.Plural = Plural

local function ChestName(bag)
    local id = GetCollectibleForBag(bag)
    if not id or id == 0 then return "this chest" end
    local nick = GetCollectibleNickname(id)
    if nick and nick ~= "" then return nick end
    return zo_strformat("<<1>>", GetCollectibleName(id))
end

HQ.ChestName = ChestName

-- the game counts the Furnishing Vault as a house chest too; he does not
function HQ.IsChest(bag) return bag ~= nil and bag ~= BAG_FURNITURE_VAULT and IsHouseBankBag(bag) end

-- the store that is open right now: a chest, the bank, the vault, or your guild warehouse
function HQ.Here()
    if IsGuildBankOpen() then
        local w = HQ.sv.warehouse
        return w and w.guild and GetSelectedGuildBankId() == w.guild and BAG_GUILDBANK or nil
    end
    local bag = GetBankingBag()
    if bag and (HQ.IsChest(bag) or bag == BAG_BANK or bag == BAG_FURNITURE_VAULT) then return bag end
end

-- both halves of the bank open together
function HQ.Place(bag) return bag == BAG_SUBSCRIBER_BANK and BAG_BANK or bag end

function HQ.PlaceName(bag)
    bag = HQ.Place(bag)
    if bag == BAG_BANK then return "your banker" end
    if bag == BAG_FURNITURE_VAULT then return "the Furnishing Vault" end
    if bag == BAG_GUILDBANK then return "the bank of " .. (HQ.Warehouse.GuildName() or "your guild") end
    return ChestName(bag)
end

local function UniqueKey(bag, slot)
    local id = GetItemUniqueId(bag, slot)
    return id and Id64ToString(id) or nil
end

-- Furnishings in the backpack that may be stowed. Bound first, then by name.
-- "kept" counts furnishings left alone because they are locked, stolen or can't leave the pack.
function HQ.ListPack(boundOnly)
    local list, kept = {}, 0
    HQ.Fetch.Clean()
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local stack = GetSlotStackSize(BAG_BACKPACK, slot)
        -- what you asked him to fetch is for your build: not his to put away
        if stack > 0 and IsItemPlaceableFurniture(BAG_BACKPACK, slot) and not HQ.Fetch.Keeps(GetItemId(BAG_BACKPACK, slot)) then
            local bound = IsItemBound(BAG_BACKPACK, slot)
            if IsItemPlayerLocked(BAG_BACKPACK, slot) or IsItemStolen(BAG_BACKPACK, slot)
                or GetItemBindType(BAG_BACKPACK, slot) == BIND_TYPE_ON_PICKUP_BACKPACK then
                kept = kept + 1
            elseif bound or not boundOnly then
                list[#list + 1] = {
                    slot = slot, key = UniqueKey(BAG_BACKPACK, slot), bound = bound,
                    name = zo_strformat("<<1>>", GetItemName(BAG_BACKPACK, slot)), count = stack,
                }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.bound ~= b.bound then return a.bound end
        if a.name ~= b.name then return a.name < b.name end
        return a.slot < b.slot
    end)
    return list, kept
end

-- Best place in the chest: top up a matching stack, otherwise the first empty slot.
local function FindPlace(destBag, item, emptyOnly)
    if not emptyOnly then
        local want = GetItemInstanceId(BAG_BACKPACK, item.slot)
        for slot = 0, GetBagSize(destBag) - 1 do
            local stack, max = GetSlotStackSize(destBag, slot)
            if stack > 0 and stack < max and GetItemInstanceId(destBag, slot) == want
                and IsItemBound(destBag, slot) == item.bound then
                return slot, max - stack, stack
            end
        end
    end
    local empty = FindFirstEmptySlotInBag(destBag)
    if empty then return empty, nil, 0 end
end

-- a word about your own backpack, only when it is full or nearly so
local function PackNote()
    local free = GetNumBagFreeSlots(BAG_BACKPACK)
    if free == 0 then return "\n\n" .. HQ.Say("packfull") end
    if free <= 5 then return "\n\n" .. HQ.Say("packlow", { free = Plural(free, "space", "spaces") }) end
    return ""
end

-- The one door everything passes through. Furnishings may pass. Anything else needs an escort:
-- the very move he announced and you allowed with Proceed. From your pack, only the exact stack
-- he picked up himself. Your own potions, food and gear have no escort, so they never pass.
local function Move(fromBag, fromSlot, toBag, toSlot, count, escort)
    if not IsItemPlaceableFurniture(fromBag, fromSlot) then
        if not (HQ.sort and HQ.TracksAll() and escort and escort.other and escort.count == count) then return false end
        if HQ.ItemKey(fromBag, fromSlot) ~= escort.key then return false end
        if fromBag == BAG_BACKPACK and not (escort.state == "carried" and GetSlotStackSize(fromBag, fromSlot) == count) then return false end
        if fromBag == BAG_GUILDBANK or toBag == BAG_GUILDBANK or toBag == BAG_FURNITURE_VAULT then return false end
    end
    if fromBag == BAG_GUILDBANK then TransferFromGuildBank(fromSlot) return true end
    if IsProtectedFunction("RequestMoveItem") then
        return CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, count)
    end
    RequestMoveItem(fromBag, fromSlot, toBag, toSlot, count)
    return true
end
HQ.Move = Move

-- spaces left in a store; for the vault, the same sum the game shows beside its list
function HQ.FreeIn(bag)
    local free = GetNumBagFreeSlots(bag)
    if bag == BAG_FURNITURE_VAULT and GetBagSize(bag) > 0 then
        free = math.max(0, math.min(free, GetBagUseableSize(bag) - GetNumBagUsedSlots(bag)))
    end
    return free
end

-- is every store he may use for furnishings full? (the last few spaces in your bank are yours, so they don't count)
function HQ.AllFull()
    local stores = 0
    for _, bag in ipairs(HOUSE_BAGS) do
        local set = HQ.sv.chests[bag]
        if GetBagSize(bag) > 0 and set and set.furnishings then
            if HQ.FreeIn(bag) > 0 then return false end
            stores = stores + 1
        end
    end
    if GetBagSize(BAG_FURNITURE_VAULT) > 0 then
        if HQ.FreeIn(BAG_FURNITURE_VAULT) > 0 then return false end
        stores = stores + 1
    elseif IsESOPlusSubscriber() and IsCollectibleUnlocked(GetCollectibleForBag(BAG_FURNITURE_VAULT)) then
        return false            -- you have a vault, but it can't be read just now
    end
    return stores > 0 and GetNumBagFreeSlots(BAG_BANK) + (IsESOPlusSubscriber() and GetNumBagFreeSlots(BAG_SUBSCRIBER_BANK) or 0) <= HQ.Sort.BANK_KEEP
end

-- Would the vault take this piece from your pack? The game's own two questions: is there space, and is it a
-- Crown Crate piece that can still be turned into gems? The vault never takes those; a chest does.
function HQ.VaultTakes(slot)
    if CROWN_GEMIFICATION_MANAGER and CROWN_GEMIFICATION_MANAGER.IsItemGemmable(BAG_BACKPACK, slot) then return false end
    return GetBagSize(BAG_FURNITURE_VAULT) == 0 or DoesBagHaveSpaceFor(BAG_FURNITURE_VAULT, BAG_BACKPACK, slot)
end

-- A furnishing whose kind the vault doesn't hold yet: put in the way the game's own deposit does it, because
-- the vault numbers its slots itself. Only a furnishing, only from your pack, only at the open vault.
function HQ.PutInVault(slot)
    if GetBankingBag() ~= BAG_FURNITURE_VAULT or not IsItemPlaceableFurniture(BAG_BACKPACK, slot)
        or IsItemPlayerLocked(BAG_BACKPACK, slot) or IsItemStolen(BAG_BACKPACK, slot) then return false end
    local function Call(name, ...)
        if IsProtectedFunction(name) then return CallSecureProtected(name, ...) end
        _G[name](...)
        return true
    end
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then ClearCursor() end
    Call("PickupInventoryItem", BAG_BACKPACK, slot)
    Call("PlaceInTransfer")
    return true
end

-- A furnishing that found no room at home, into the one guild bank you chose. Only from your pack, never a bound piece.
function HQ.GiveToGuild(slot)
    local w = HQ.sv.warehouse
    if not (w and w.guild) or not IsGuildBankOpen() or GetSelectedGuildBankId() ~= w.guild then return false end
    if not DoesPlayerHaveGuildPermission(w.guild, GUILD_PERMISSION_BANK_DEPOSIT) then return false end
    if not IsItemPlaceableFurniture(BAG_BACKPACK, slot) or IsItemPlayerLocked(BAG_BACKPACK, slot)
        or IsItemStolen(BAG_BACKPACK, slot) or IsItemBound(BAG_BACKPACK, slot) then return false end
    TransferToGuildBank(BAG_BACKPACK, slot)
    return true
end

-- ---------------------------------------------------------------- stowing

local function Finish(reason)
    EVENT_MANAGER:UnregisterForUpdate(HQ.name .. "Stow")
    local job = HQ.job
    HQ.job = nil
    if not job then return end
    local t, line = Title(), nil
    local moved = Plural(job.pieces, "piece", "pieces")
    if reason == "closed" then
        line = "The chest was closed, " .. t .. ". I had stowed " .. moved .. "."
    elseif reason == "stopped" then
        line = HQ.Say("stop", { n = moved })
    elseif job.pieces == 0 and job.noRoom > 0 then
        line = HQ.Say("full", { chest = job.chest })
    elseif job.noRoom > 0 then
        line = "I stowed " .. moved .. ", " .. t .. ", and then " .. job.chest .. " was full. "
            .. Plural(job.noRoom, "stack is", "stacks are") .. " still in your pack."
    elseif job.pieces == 0 then
        line = "Nothing would move, " .. t .. ". I find that suspicious."
    else
        line = HQ.Say("done", { n = moved, chest = job.chest })
    end
    if #job.refused > 0 then
        line = line .. " The gods would not take: " .. table.concat(job.refused, ", ") .. "."
    end
    HQ.line = line
    HQ.Shop.Note()
    d("|cC5A45A[Quartermaster]|r " .. line)
    HQ.Refresh()
end

local function Tick()
    local job = HQ.job
    if not job then return end
    if GetBankingBag() ~= job.bag then return Finish("closed") end

    local now = GetFrameTimeMilliseconds()
    local w = job.waiting
    if w then
        local left = GetSlotStackSize(BAG_BACKPACK, w.item.slot)
        if UniqueKey(BAG_BACKPACK, w.item.slot) ~= w.item.key then left = 0 end
        local there = GetSlotStackSize(job.bag, w.toSlot)
        if left < w.before and there > w.destBefore then
            job.pieces = job.pieces + (w.before - left)
            job.waiting = nil
            if left <= 0 then job.index = job.index + 1 end
            job.emptyOnly = false
            HQ.Refresh()
        elseif now - w.since > TIMEOUT_MS then
            job.waiting = nil
            if w.topUp then
                job.emptyOnly = true           -- the stacks would not merge: try an empty slot
            else
                job.refused[#job.refused + 1] = w.item.name
                job.index = job.index + 1
                job.emptyOnly = false
                if #job.refused >= 3 then return Finish("done") end
            end
        end
        return
    end

    local item = job.list[job.index]
    if not item then return Finish("done") end
    local have = GetSlotStackSize(BAG_BACKPACK, item.slot)
    -- the slot must still hold the same, still unlocked piece we listed
    if have == 0 or UniqueKey(BAG_BACKPACK, item.slot) ~= item.key
        or IsItemPlayerLocked(BAG_BACKPACK, item.slot) then
        job.index = job.index + 1
        return
    end
    local toSlot, room, destBefore = FindPlace(job.bag, item, job.emptyOnly)
    if not toSlot then
        job.noRoom = job.noRoom + 1
        job.index = job.index + 1
        job.emptyOnly = false
        return
    end
    local count = room and math.min(have, room) or have
    job.waiting = { item = item, toSlot = toSlot, before = have, destBefore = destBefore, topUp = room ~= nil, since = now }
    Move(BAG_BACKPACK, item.slot, job.bag, toSlot, count)
end

function HQ.Stow()
    if HQ.job then return Finish("stopped") end
    if HQ.sort then return end
    local bag = GetBankingBag()
    local set = HQ.IsChest(bag) and HQ.sv.chests[bag]
    if not set or not set.furnishings then return end
    local list = HQ.ListPack(set.boundOnly)
    if #list == 0 then return HQ.Refresh() end
    HQ.line = nil
    HQ.job = { bag = bag, chest = ChestName(bag), list = list, index = 1, pieces = 0, noRoom = 0, refused = {} }
    EVENT_MANAGER:RegisterForUpdate(HQ.name .. "Stow", TICK_MS, Tick)
    HQ.Refresh()
end

-- ---------------------------------------------------------------- taking stock
-- Reads only: every storage chest (except the ones you said No to), your bank, the
-- Furnishing Vault, and his notes on your guild warehouse, all from one open chest. Finds pieces split over several places that could share a stack.

-- the vault and the guild bank number their slots their own way
function HQ.EachSlot(bag, visit)
    local nextSlot = bag == BAG_FURNITURE_VAULT and GetNextFurnitureVaultSlotId or bag == BAG_GUILDBANK and GetNextGuildBankSlotId
    if nextSlot then
        local slot = nextSlot(nil)
        while slot do
            visit(slot)
            slot = nextSlot(slot)
        end
    else
        for slot = 0, GetBagSize(bag) - 1 do visit(slot) end
    end
end

function HQ.ItemKey(bag, slot)
    return tostring(GetItemInstanceId(bag, slot)) .. (IsItemBound(bag, slot) and "b" or "u")
end

-- kinds the game will not let share a stack, though they look alike: he tried, and leaves them be from then on
function HQ.WontStack(key) return HQ.sv.wontstack ~= nil and HQ.sv.wontstack[key] == true end
function HQ.NeverStack(key)
    HQ.sv.wontstack = HQ.sv.wontstack or {}
    HQ.sv.wontstack[key] = true
end
-- a piece that would not come along at all: once may be a slow moment, twice is a no
function HQ.Balked(key)
    HQ.sv.balked = HQ.sv.balked or {}
    HQ.sv.balked[key] = (HQ.sv.balked[key] or 0) + 1
    if HQ.sv.balked[key] >= 2 then HQ.NeverStack(key) end
end

-- sv.track: "furnishings" or "all"; nil until you have answered
function HQ.TracksAll() return HQ.sv.track == "all" end

-- which count a thing belongs to; nil when he was asked to mind furnishings only
function HQ.KindOf(bag, slot)
    if IsItemPlaceableFurniture(bag, slot) then return "furnishing" end
    if not HQ.TracksAll() then return nil end
    local itemType = GetItemType(bag, slot)
    if itemType == ITEMTYPE_POTION then return "potion" end
    if itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK then return "food" end
    return "other"
end

local function NewLedger() return { pieces = 0, places = 0, saved = 0, split = {}, by = {}, names = {}, kinds = {}, order = {} } end

local function Add(ledger, place, key, name, pieces, slots, max)
    if not ledger.by[place] then
        ledger.by[place] = 0
        ledger.names[#ledger.names + 1] = place
        ledger.places = ledger.places + 1
    end
    ledger.by[place] = ledger.by[place] + pieces
    ledger.pieces = ledger.pieces + pieces
    local kind = ledger.kinds[key]
    if not kind then
        kind = { key = key, name = name, total = 0, slots = 0, max = 1, at = {}, where = {} }
        ledger.kinds[key] = kind
        ledger.order[#ledger.order + 1] = kind
    end
    kind.total, kind.slots, kind.max = kind.total + pieces, kind.slots + slots, math.max(kind.max, max)
    if not kind.at[place] then kind.at[place] = 0; kind.where[#kind.where + 1] = place end
    kind.at[place] = kind.at[place] + pieces
    if place == "the vault" then kind.vaultSlots = (kind.vaultSlots or 0) + slots end
end

local function FindSplits(ledger)
    for _, kind in ipairs(ledger.order) do
        -- the vault piles up one kind without a stack limit, so the rest can all join it
        kind.saves = kind.slots - (kind.vaultSlots or math.ceil(kind.total / kind.max))
        if kind.saves > 0 and not HQ.WontStack(kind.key) then
            ledger.saved = ledger.saved + kind.saves
            ledger.split[#ledger.split + 1] = kind
        end
    end
    table.sort(ledger.split, function(x, y)
        if x.saves ~= y.saves then return x.saves > y.saves end
        return x.name < y.name
    end)
end

-- Returns two ledgers: the furnishings, and everything else (empty when he minds furnishings only).
function HQ.CountStores()
    local places = {}
    for _, bag in ipairs(HOUSE_BAGS) do
        local set = HQ.sv.chests[bag]
        -- a chest you said No to holds no furnishings of his, but other things in it may still match
        local others = set and not set.furnishings
        if GetBagSize(bag) > 0 and (not others or HQ.TracksAll() and not set.alone) then
            places[#places + 1] = { bag = bag, name = ChestName(bag), othersOnly = others }
        end
    end
    places[#places + 1] = { bag = BAG_BANK, name = "your bank" }
    places[#places + 1] = { bag = BAG_SUBSCRIBER_BANK, name = "your bank" }
    places[#places + 1] = { bag = BAG_FURNITURE_VAULT, name = "the vault" }

    local count, rest = NewLedger(), NewLedger()
    rest.of = { potion = 0, food = 0, other = 0 }
    local function Record(what, ...)
        if what == "furnishing" then return Add(count, ...) end
        Add(rest, ...)
        rest.of[what] = rest.of[what] + select(4, ...)
    end
    for _, place in ipairs(places) do
        HQ.EachSlot(place.bag, function(slot)
            local stack, max = GetSlotStackSize(place.bag, slot)
            local what = stack > 0 and HQ.KindOf(place.bag, slot)
            if what and not (place.othersOnly and what == "furnishing") then
                Record(what, place.name, HQ.ItemKey(place.bag, slot), zo_strformat("<<1>>", GetItemName(place.bag, slot)), stack, 1, max)
            end
        end)
    end
    local notes = HQ.Warehouse.Notes()
    if notes then
        for _, k in ipairs(notes.list) do
            local what = k.what or "furnishing"
            if what == "furnishing" or HQ.TracksAll() then Record(what, HQ.Warehouse.GuildName(), k.key, k.name, k.count, k.slots, k.max) end
        end
    end
    FindSplits(count)
    FindSplits(rest)
    return count, rest
end

local LIST_MAX = 15
local HOARD = 500          -- furnishings: from here on he has something to say about it
local function ListSplits(title, ledger)
    d("|cC5A45A[Quartermaster]|r " .. title)
    for i, kind in ipairs(ledger.split) do
        if i > LIST_MAX then
            d("  ... and " .. Plural(#ledger.split - LIST_MAX, "more kind", "more kinds") .. ".")
            break
        end
        local where = {}
        for _, name in ipairs(kind.where) do where[#where + 1] = name .. " (" .. kind.at[name] .. ")" end
        d("  " .. kind.name .. ": " .. table.concat(where, ", ") .. " - frees " .. kind.saves)
    end
end

-- Stolen furnishings in your pack. He can't store them, but he does have an opinion, once for every new catch.
-- Returns his remark, or nil; what they are is always in chat.
local spied
function HQ.Spied()
    local pieces, names, at = 0, {}, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local stack = GetSlotStackSize(BAG_BACKPACK, slot)
        if stack > 0 and IsItemPlaceableFurniture(BAG_BACKPACK, slot) and IsItemStolen(BAG_BACKPACK, slot) then
            local name = zo_strformat("<<1>>", GetItemName(BAG_BACKPACK, slot))
            if not at[name] then at[name] = 0; names[#names + 1] = name end
            at[name], pieces = at[name] + stack, pieces + stack
        end
    end
    if pieces == 0 then spied = nil return nil end
    table.sort(names)
    for i, name in ipairs(names) do names[i] = name .. " (" .. at[name] .. ")" end
    local catch = table.concat(names, ", ")
    local pirharri, cambio = HQ.HasAssistant("Pirharri"), HQ.HasAssistant("Cambio")
    d("|cC5A45A[Quartermaster]|r Stolen, so I can't store " .. (pieces == 1 and "it" or "them") .. ": " .. catch .. ". To keep "
        .. (pieces == 1 and "it" or "them") .. ", have a fence in an Outlaws Refuge" .. (cambio and " or Cambio" or "") .. " launder "
        .. (pieces == 1 and "it" or "them") .. " first." .. (pirharri and " Pirharri only buys." or ""))
    if catch == spied then return nil end
    -- who might take care of it: only those you have
    local who = {}
    if HQ.HasCompanion("Ember") then who[#who + 1] = "Ember" end
    if pirharri then who[#who + 1] = "Pirharri" end
    if cambio then who[#who + 1] = "Cambio" end
    local key, fence = "stolen", who[math.random(math.max(1, #who))]
    if not HQ.HasOwn("stolen") then
        local left = {}
        for _, name in ipairs(who) do if HQ.Rested("stolen" .. name) then left[#left + 1] = name end end
        key = "stolen" .. (left[math.random(math.max(1, #left))] or "Nobody")
    end
    spied = catch
    if not HQ.Rested(key) then return nil end
    return HQ.Say(key, { what = pieces == 1 and "a stolen item" or pieces .. " stolen items", that = pieces == 1 and "that" or "those",
        fence = fence or "A friend at the Refuge" })
end

-- lead: something he says first, when counting follows from an answer
function HQ.TakeStock(lead)
    if HQ.Warehouse.ShouldAsk() then return HQ.Warehouse.Ask(HQ.TakeStock) end
    if HQ.job or HQ.sort or HQ.Yard.IsBusy() then return end
    HQ.Sort.leavePack = nil
    local count, rest = HQ.CountStores()
    d("|cC5A45A[Quartermaster]|r Furnishings by place:")
    for _, name in ipairs(count.names) do d("  " .. name .. ": " .. count.by[name]) end
    -- he only promises what he can really do: his moves at home, and the errand in town
    local offer = HQ.Sort.Offer()
    local able = HQ.Sort.homeSpaces + HQ.Sort.errandSpaces
    local n, places = Plural(count.pieces, "furnishing", "furnishings"), Plural(count.places, "place", "places")
    local lists = {}       -- printed last, so they are the first thing you see in chat
    local function Later(title, ledger) lists[#lists + 1] = function() ListSplits(title, ledger) end end
    if able > 0 then
        HQ.line = HQ.Say("stock", { n = n, places = places, free = Plural(able, "space", "spaces") })
        if count.saved > 0 then Later("Furnishings kept in more than one place:", count) end
    elseif count.saved > 0 then
        HQ.line = HQ.Say("settled", { n = n, places = places })
        Later("Kept in more than one place. Either the stacks are too big to join whole, or one is in a chest I may not touch:", count)
    else
        HQ.line = HQ.Say("tidy")
    end
    local main = HQ.line
    if HQ.TracksAll() then
        d("|cC5A45A[Quartermaster]|r Everything else: " .. Plural(rest.of.potion, "potion", "potions") .. ", "
            .. rest.of.food .. " food and drink, " .. Plural(rest.of.other, "other item", "other items") .. ".")
        if rest.saved > 0 then
            Later("Other things kept in more than one stack:", rest)
            if HQ.Sort.otherMoves == 0 then
                HQ.line = HQ.line .. "\n\n" .. HQ.Say("others", { free = Plural(rest.saved, "more space", "more spaces") })
            end
        else
            HQ.line = HQ.line .. "\n\n" .. HQ.Say("otherstidy")
        end
    end
    -- a remark on the size of the collection, now and then
    local stolen = HQ.Spied()
    if stolen then
        main, HQ.line = main .. "\n\n" .. stolen, HQ.line .. "\n\n" .. stolen
    elseif HQ.AllFull() and HQ.Sometimes("allfull") then
        local joke = "\n\n" .. HQ.Say("allfull")
        main, HQ.line = main .. joke, HQ.line .. joke
    elseif count.pieces >= HOARD and HQ.Sort.spill + HQ.Sort.over + HQ.Sort.homeless == 0 and HQ.Sometimes("hoard") then
        local years = math.floor(count.pieces / 365 + 0.5)
        local joke = "\n\n" .. HQ.Say("hoard", { years = Plural(years, "year", "years") })
        main, HQ.line = main .. joke, HQ.line .. joke
    end
    HQ.tookStock = true
    d("|cC5A45A[Quartermaster]|r " .. HQ.line)
    for _, list in ipairs(lists) do list() end
    HQ.Shop.Note()
    HQ.Toons.Note()
    HQ.Toons.List()
    local strangers = HQ.Sort.Unasked()
    if #strangers > 2 then d("|cC5A45A[Quartermaster]|r Chests I have not been introduced to: " .. table.concat(strangers, ", ")) end
    local reminder = HQ.Warehouse.Reminder()
    if reminder then d("|cC5A45A[Quartermaster]|r " .. reminder) end
    if offer then
        -- his window has room for one matter at a time; the rest is in chat
        d("|cC5A45A[Quartermaster]|r " .. offer)
    end
    -- the potions and such are in chat: with furnishings to talk about they only confuse
    if HQ.Sort.offered or HQ.Sort.spill + HQ.Sort.over + HQ.Sort.homeless > 0 then HQ.line = main end
    if HQ.Sort.offered then
        HQ.line = main
    elseif reminder or offer then
        HQ.line = HQ.line .. (offer and "\n\n" .. offer or "") .. (reminder and "\n\n" .. reminder or "")
    end
    if type(lead) == "string" then HQ.line = lead .. "\n\n" .. HQ.line end
    HQ.Refresh()
end

-- ---------------------------------------------------------------- the window

local function Button(name, width, onClick)
    local b = CreateControlFromVirtual(HQ.name .. name, HQ.win, "ZO_DefaultButton")
    b:SetDimensions(width, 28)
    b:ClearAnchors()
    b:SetHandler("OnClicked", onClick)
    return b
end

-- he has two places on the screen: one for your own stores, one for the guild bank, each where you last put him
local function PutWindow(atGuild)
    local x, y = HQ.sv.x, HQ.sv.y
    if atGuild and HQ.sv.guildX and HQ.sv.guildY then x, y = HQ.sv.guildX, HQ.sv.guildY end
    HQ.win:ClearAnchors()
    if x and y then
        HQ.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    else
        HQ.win:SetAnchor(TOPRIGHT, ZO_SharedRightPanelBackground, TOPLEFT, -40, 60)
    end
    if atGuild then HQ.hint:SetHidden(HQ.sv.guildX ~= nil) else HQ.hint:SetHidden(HQ.sv.x ~= nil) end
end

local function BuildWindow()
    local win = WINDOW_MANAGER:CreateTopLevelWindow(HQ.name .. "Window")
    HQ.win = win
    win:SetDimensions(420, 440)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)          -- never behind the bank's own window, where he couldn't be reached
    win:SetHidden(true)
    win:SetHandler("OnMoveStop", function(self)
        if IsGuildBankOpen() then HQ.sv.guildX, HQ.sv.guildY = self:GetLeft(), self:GetTop()
        else HQ.sv.x, HQ.sv.y = self:GetLeft(), self:GetTop() end
        PutWindow(IsGuildBankOpen())
    end)
    -- the four-way arrow, so you can see that he can be moved
    win:SetHandler("OnMouseEnter", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_PAN) end)
    win:SetHandler("OnMouseExit", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end)

    -- a solid back, so whatever is behind the window doesn't show through his words
    local back = WINDOW_MANAGER:CreateControl(HQ.name .. "Back", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    CreateControlFromVirtual(HQ.name .. "BG", win, "ZO_DefaultBackdrop"):SetAnchorFill(win)

    local head = WINDOW_MANAGER:CreateControl(HQ.name .. "Head", win, CT_LABEL)
    head:SetFont("ZoFontWinH3")
    head:SetColor(0.77, 0.64, 0.35, 1)
    head:SetText("Houser's Quartermaster")
    head:SetAnchor(TOP, win, TOP, 0, 6)

    local hint = WINDOW_MANAGER:CreateControl(HQ.name .. "Hint", win, CT_LABEL)
    hint:SetFont("ZoFontGameSmall")
    hint:SetColor(0.6, 0.6, 0.6, 1)
    hint:SetText("Drag me wherever you like")
    hint:SetAnchor(TOP, head, BOTTOM, 0, -4)
    HQ.hint = hint

    local text = WINDOW_MANAGER:CreateControl(HQ.name .. "Text", win, CT_LABEL)
    text:SetFont("ZoFontGame")
    text:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 50)
    text:SetDimensions(388, 228)
    text:SetVerticalAlignment(TEXT_ALIGN_TOP)
    HQ.text = text

    HQ.b1 = Button("B1", 388, function() if HQ.b1.run then HQ.b1.run() end end)
    HQ.b1:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -136)
    HQ.b2 = Button("B2", 190, function() if HQ.b2.run then HQ.b2.run() end end)
    HQ.b2:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -106)
    HQ.b3 = Button("B3", 190, function() if HQ.b3.run then HQ.b3.run() end end)
    HQ.b3:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 214, -106)
    HQ.b4 = Button("B4", 190, HQ.TakeStock)
    HQ.b4:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -76)
    HQ.b4:SetText("Take stock")
    HQ.b5 = Button("B5", 190, function() HQ.Setup.Ask() end)
    HQ.b5:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 214, -76)
    HQ.b6 = Button("B6", 190, function() HQ.Homes.Open() end)
    HQ.b6:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -44)
    HQ.b6:SetText("Your homes")
    -- same as pressing Escape: the game ends the visit to the chest, and a running job stops cleanly
    -- at the guild bank he only steps aside himself: you may be there for something else
    HQ.b7 = Button("B7", 190, function()
        if IsGuildBankOpen() and not HQ.sort then HQ.aside = true; return HQ.RefreshFragments() end
        for name in pairs(HQ.scenes) do SCENE_MANAGER:Hide(name) end
    end)
    HQ.b7:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 214, -44)
    HQ.b7:SetText("Close chest")
    HQ.b8 = Button("B8", 388, function() HQ.sv.track, HQ.sv.wontstack, HQ.sv.balked = nil, nil, nil; HQ.line = nil; HQ.Refresh() end)
    HQ.b8:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -12)
end

local function Set(button, label, run, enabled)
    button:SetHidden(label == nil)
    if label then
        button:SetText(label)
        button.run = run
        button:SetEnabled(enabled ~= false)
    end
end

-- the window grows when he has a lot to say, so no line is ever cut off
local TEXT_MIN, FRAME = 228, 218
local function FitWindow()
    HQ.text:SetHeight(2000)
    local height = math.max(TEXT_MIN, math.ceil(HQ.text:GetTextHeight()) + 8)
    HQ.text:SetHeight(height)
    HQ.win:SetHeight(height + FRAME)
end

local Show
function HQ.Refresh()
    if not HQ.win or not HQ.Here() then return end
    Show()
    FitWindow()
end

function Show()
    if not HQ.win then return end
    local bag = HQ.Here()
    local isChest = HQ.IsChest(bag)
    local sv, t, busy = HQ.sv, Title(), HQ.job ~= nil or HQ.sort ~= nil
    local set, chest = isChest and sv.chests[bag] or nil, isChest and ChestName(bag) or nil
    HQ.b4:SetEnabled(not busy and bag ~= BAG_GUILDBANK)
    HQ.b5:SetEnabled(not busy)
    HQ.b5:SetText("Call me...")
    HQ.b7:SetText(isChest and "Close chest" or bag == BAG_GUILDBANK and not HQ.sort and "Step aside" or "Close")
    HQ.b8:SetHidden(sv.track == nil)
    HQ.b8:SetEnabled(not busy)
    HQ.b8:SetText(HQ.TracksAll() and "In every chest, watch: everything" or "In every chest, watch: furnishings only")

    -- asked once for the account, right after how to address you
    if not sv.track and not busy then
        local function Track(what)
            return function()
                sv.track = what
                HQ.line = HQ.Say(what == "all" and "trackall" or "trackfurnishings")
                if HQ.tookStock then return HQ.TakeStock(HQ.line) end   -- his count just changed: count again
                HQ.Refresh()
            end
        end
        HQ.b4:SetEnabled(false)
        HQ.text:SetText((HQ.line and HQ.line .. "\n\n" or "") .. HQ.Say("asktrack"))
        Set(HQ.b1)
        Set(HQ.b2, "Furnishings only", Track("furnishings"))
        Set(HQ.b3, "Everything", Track("all"))
        return
    end

    local function Answer(yes)
        return function()
            sv.chests[bag] = { furnishings = yes, boundOnly = false, name = chest }
            HQ.asking = nil
            if not HQ.sort then HQ.line = nil end      -- mid-delivery he still needs the next store
            HQ.tookStock = nil
            HQ.Sort.Renew()      -- this chest may change what he can do
            HQ.Refresh()
        end
    end

    if HQ.sort and not (isChest and not set) then      -- a chest he doesn't know is asked about first, even mid-delivery
        HQ.text:SetText((HQ.line or HQ.Sort.Working()) .. "\n\n" .. HQ.Sort.Progress() .. PackNote())
        Set(HQ.b1, HQ.sort.stopping and "Stop now" or "Stop", HQ.Sort.Stop)
        Set(HQ.b2, HQ.sort.nextBag and "Skip that one" or nil, HQ.Sort.Skip)
        Set(HQ.b3)
        return
    end

    -- chests he was never told about, and nothing else to do
    if HQ.Sort.strangers and HQ.tookStock and not HQ.Sort.offered and not busy then
        HQ.text:SetText(HQ.line or "")
        Set(HQ.b1, "Leave those alone", HQ.Sort.LeaveUnasked)
        Set(HQ.b2, "I will show you", function() HQ.Sort.Decline(); HQ.line = nil; HQ.Refresh() end)
        Set(HQ.b3)
        return
    end

    if not isChest then
        if HQ.Sort.offered then
            HQ.text:SetText((HQ.line and HQ.line .. "\n\n" or "") .. HQ.Sort.offered)
            Set(HQ.b1, "Proceed", HQ.Sort.Proceed)
            Set(HQ.b2, "Not now", function() HQ.Sort.guildNo = bag == BAG_GUILDBANK or nil; HQ.Sort.Decline(); HQ.line = nil; HQ.Refresh(); HQ.RefreshFragments() end)
            if bag ~= BAG_GUILDBANK and HQ.Sort.packPieces > 0 then
                Set(HQ.b3, "Leave my pack", HQ.Sort.LeavePack)
                return
            end
        else
            HQ.text:SetText((HQ.line or bag == BAG_GUILDBANK and HQ.Sort.GuildWord() or HQ.Say(bag == BAG_FURNITURE_VAULT and "vault" or "athand", { place = HQ.PlaceName(bag) })) .. PackNote())
            Set(HQ.b1)
            Set(HQ.b2)
        end
        Set(HQ.b3)
        return
    end

    if not set or HQ.asking == bag then
        HQ.text:SetText((HQ.line and HQ.line .. "\n\n" or "") .. HQ.Say("ask", { chest = chest }))
        Set(HQ.b1)
        Set(HQ.b2, "Yes", Answer(true))
        Set(HQ.b3, "No", Answer(false))
        return
    end

    -- the old answer stands until a new one is given
    local function AskAgain() HQ.asking = bag; HQ.line = nil; HQ.Refresh() end

    -- a new name may mean a new job: ask once
    set.name = set.name or chest
    if set.name ~= chest and not busy then
        HQ.text:SetText(HQ.Say("renamed", { old = set.name, chest = chest }))
        Set(HQ.b1)
        Set(HQ.b2, "Yes, ask me again", AskAgain)
        Set(HQ.b3, "No, same as before", function() set.name = chest; HQ.line = nil; HQ.Refresh() end)
        return
    end

    if HQ.Sort.offered and not busy then
        HQ.text:SetText((HQ.line and HQ.line .. "\n\n" or "") .. HQ.Sort.offered)   -- the offer stays in sight whatever else he says
        Set(HQ.b1, "Proceed", HQ.Sort.Proceed)
        Set(HQ.b2, "Not now", function() HQ.Sort.Decline(); HQ.line = nil; HQ.Refresh() end)
        if HQ.Sort.packPieces > 0 then Set(HQ.b3, "Leave my pack", HQ.Sort.LeavePack)
        elseif set and set.furnishings and #HQ.ListPack(set.boundOnly) > 0 then Set(HQ.b3, "Stow furnishings", HQ.Stow) else Set(HQ.b3) end
        return
    end

    if not set.furnishings then
        HQ.text:SetText((HQ.line or HQ.Say("leave", { chest = chest })) .. PackNote())
        Set(HQ.b1)
        Set(HQ.b2, "Change answer", AskAgain)
        Set(HQ.b3)
        return
    end

    if busy then
        HQ.text:SetText("Stowing, " .. t .. ". " .. Plural(HQ.job.pieces, "piece", "pieces") .. " so far.")
        Set(HQ.b1, "Stop", HQ.Stow)
        Set(HQ.b2, "Change answer", AskAgain, false)
        Set(HQ.b3, set.boundOnly and "Bound only" or "Bound first", nil, false)
        return
    end

    local list, kept = HQ.ListPack(set.boundOnly)
    local bound, unbound = 0, 0
    for _, item in ipairs(list) do
        if item.bound then bound = bound + item.count else unbound = unbound + item.count end
    end
    local line = HQ.line
    if not line then
        if #list == 0 then
            line = HQ.Say("empty") .. "\n\n" .. HQ.Say("athand")
        else
            line = "You are carrying " .. Plural(bound, "bound piece", "bound pieces")
            if not set.boundOnly then line = line .. " and " .. Plural(unbound, "unbound piece", "unbound pieces") end
            line = line .. ", " .. t .. ". There " .. (GetNumBagFreeSlots(bag) == 1 and "is " or "are ")
                .. Plural(GetNumBagFreeSlots(bag), "free space", "free spaces") .. " in " .. chest .. "."
        end
        if kept > 0 then line = line .. " " .. Plural(kept, "locked or stolen stack stays", "locked or stolen stacks stay") .. " with you." end
    end
    HQ.text:SetText(line .. PackNote())
    Set(HQ.b1, "Stow furnishings", HQ.Stow, #list > 0)
    Set(HQ.b2, "Change answer", AskAgain)
    Set(HQ.b3, set.boundOnly and "Bound only" or "Bound first", function()
        set.boundOnly = not set.boundOnly
        HQ.line = nil
        HQ.Refresh()
    end)
end

-- ---------------------------------------------------------------- start

local function OnLoaded(_, addon)
    if addon ~= HQ.name then return end
    EVENT_MANAGER:UnregisterForEvent(HQ.name, EVENT_ADD_ON_LOADED)
    HQ.sv = ZO_SavedVars:NewAccountWide("HousersQuartermaster_SV", 1, nil, defaults, GetWorldName())
    HQ.sv.chests[BAG_FURNITURE_VAULT] = nil      -- 0.8.0 asked about the vault by mistake
    BuildWindow()
    HQ.Homes.Start()
    HQ.Circle.Start()
    HQ.Piles.Start()
    HQ.PickUp.Start()
    HQ.Back.Start()
    HQ.Warehouse.Start()
    HQ.Toons.Start()
    HQ.Past.Start()
    HQ.Shop.Start()
    HQ.Elsewhere.Start()
    -- at a chest he always shows; at a bank or the vault in your own home, or when there is work
    HQ.scenes = {
        houseBank = function() return true end,
        furnitureVault = function() return true end,
        bank = function() return HQ.sort ~= nil or IsOwnerOfCurrentHouse() end,
        -- on the Deposit tab he would cover your pack: there he stays only while he has an offer or a job
        guildBank = function()
            return HQ.Here() == BAG_GUILDBANK and (HQ.guildSeen or HQ.sort ~= nil) and not (HQ.aside and not HQ.sort) and (HQ.sort ~= nil or HQ.Sort.offered ~= nil or not INVENTORY_FRAGMENT:IsShowing())
        end,
    }
    local fragments = {}
    function HQ.RefreshFragments() for _, f in ipairs(fragments) do f:Refresh() end end
    local function Changed(_, new)
        if new == SCENE_SHOWING then
            PutWindow(IsGuildBankOpen())
            if IsGuildBankOpen() and not HQ.guildSeen then
                -- should the game never say that the bank is ready, he shows up anyway
                EVENT_MANAGER:RegisterForUpdate(HQ.name .. "Guild", 3000, function()
                    EVENT_MANAGER:UnregisterForUpdate(HQ.name .. "Guild")
                    if IsGuildBankOpen() and not HQ.guildSeen then HQ.Sort.AtGuild() end
                end)
            end
            HQ.line = nil
            HQ.Sort.Renew()
            HQ.asking = nil
            HQ.tookStock = nil
            HQ.Shop.Note()
            HQ.Refresh()
            if not HQ.Setup.IsDone() then HQ.Setup.Ask()
            elseif not IsGuildBankOpen() then HQ.Sort.Resume() end   -- the guild bank fills in a moment later: see AtGuild
        elseif new == SCENE_HIDDEN then
            HQ.Setup.Hide()
            HQ.Warehouse.Hide()
            HQ.Sort.guildNo, HQ.Sort.guildTold, HQ.aside, HQ.guildSeen = nil, nil, nil, nil
            EVENT_MANAGER:UnregisterForUpdate(HQ.name .. "Guild")
        end
    end
    for name, wanted in pairs(HQ.scenes) do
        local scene = SCENE_MANAGER:GetScene(name)
        local fragment = ZO_SimpleSceneFragment:New(HQ.win)
        fragment:SetConditional(wanted)
        fragments[#fragments + 1] = fragment
        scene:AddFragment(fragment)
        scene:RegisterCallback("StateChange", Changed)
    end
    INVENTORY_FRAGMENT:RegisterCallback("StateChange", function()
        if IsGuildBankOpen() then HQ.RefreshFragments() end
    end)
    EVENT_MANAGER:RegisterForEvent(HQ.name, EVENT_CLOSE_BANK, function() if HQ.job then Finish("closed") end end)
    -- keep the counts right when pieces are moved by hand
    local function CountAgain()
        if HQ.job or HQ.win:IsHidden() then return end
        EVENT_MANAGER:RegisterForUpdate(HQ.name .. "Recount", 250, function()
            EVENT_MANAGER:UnregisterForUpdate(HQ.name .. "Recount")
            if not HQ.job and not HQ.win:IsHidden() then HQ.Refresh() end
        end)
    end
    -- only when a piece is moved or locked, not for wear, charges or dyes (one filter value per registration)
    for name, reason in pairs({ Moved = INVENTORY_UPDATE_REASON_DEFAULT, Locked = INVENTORY_UPDATE_REASON_PLAYER_LOCKED }) do
        EVENT_MANAGER:RegisterForEvent(HQ.name .. name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, CountAgain)
        EVENT_MANAGER:AddFilterForEvent(HQ.name .. name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, reason)
    end
end

EVENT_MANAGER:RegisterForEvent(HQ.name, EVENT_ADD_ON_LOADED, OnLoaded)
