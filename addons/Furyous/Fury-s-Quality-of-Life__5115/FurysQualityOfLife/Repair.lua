-- Fury's Quality of Life - auto repair with repair kits
-- Idea from Wizard's Wardrobe by STUDLETON, ownedbynico and JN_Slevin (credited in the
-- settings, README and ESOUI page). Our own code.
--
-- When a piece of gear you have on drops to the durability you pick (25% unless you change it),
-- it is repaired with a repair kit from your bag. A Crown Repair Kit (from the Crown Store)
-- repairs everything you have on at once; the ordinary kits (Petty to Grand) repair one piece
-- each. You choose whether Crown Repair Kits go first or only when the ordinary kits are gone.
-- Group repair kits are never used. Nothing happens in combat or while dead: it waits until the
-- fight is over or you are back on your feet. When gear needs a repair and there is no kit, an
-- optional warning says so (once, until you have kits again or change zones).
--
-- With "Gear in your bag too", damaged gear in your backpack (gear you took off) is repaired
-- with ordinary kits as well; a Crown Repair Kit only repairs what you have on.
-- With "Repair at merchants", talking to a merchant who repairs pays gold to repair everything,
-- worn and in your bag, at any durability, and a chat line says what it cost.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Repair"
local LATER_NAME = QOL.name .. "RepairLater"
local BUSY_MS = 2000           -- after a repair, let the game catch up before looking again

local busyUntil = 0
local warnedOut = false

local function WhereOk()
    return QOL.SV().repairWhere == "always" or QOL.InInstance()
end

-- The kits in the bag: Crown Repair Kits, and the ordinary kits with their tier and count.
local function Kits()
    local crown, plain = {}, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsItemRepairKit(BAG_BACKPACK, slot) then
            local _, stack = GetItemInfo(BAG_BACKPACK, slot)
            if GetItemType(BAG_BACKPACK, slot) == ITEMTYPE_CROWN_REPAIR then
                crown[#crown + 1] = { slot = slot, count = stack }
            elseif IsItemNonCrownRepairKit(BAG_BACKPACK, slot) and IsItemNonGroupRepairKit(BAG_BACKPACK, slot) then
                plain[#plain + 1] = { slot = slot, count = stack, tier = GetRepairKitTier(BAG_BACKPACK, slot) }
            end
        end
    end
    table.sort(plain, function(a, b) return a.tier < b.tier end)
    return crown, plain
end

local function CountKits(list)
    local n = 0
    for _, kit in ipairs(list) do n = n + kit.count end
    return n
end

-- Pieces in a bag at or below the chosen durability: list of { bag, slot }, and the lowest durability.
local function ToRepair(bag, list, lowest)
    local limit = QOL.SV().repairAt
    for slot = 0, GetBagSize(bag) - 1 do
        if DoesItemHaveDurability(bag, slot) then
            local condition = GetItemCondition(bag, slot)
            if condition <= limit then
                list[#list + 1] = { bag = bag, slot = slot }
                if condition < lowest then lowest = condition end
            end
        end
    end
    return list, lowest
end

-- The cheapest ordinary kit that brings this piece back to 100%, or else the best one there is.
local function PickKit(plain, bag, slot)
    local missing = 100 - GetItemCondition(bag, slot)
    local best
    for _, kit in ipairs(plain) do
        if kit.count > 0 then
            best = kit
            if GetAmountRepairKitWouldRepairItem(bag, slot, BAG_BACKPACK, kit.slot) >= missing then
                return kit
            end
        end
    end
    return best
end

function QOL.OutOfKitsAlert()
    QOL.Alert(GetString(FURYSQUALITYOFLIFE_OUT_OF_REPAIR_KITS), QOL.SV().repairSound, 1000, "bad")
end

local function WarnOut(lowest, ordinary)
    if warnedOut or not QOL.SV().repairWarn then return end
    warnedOut = true
    QOL.OutOfKitsAlert()
    if ordinary then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_GEAR_IN_YOUR_BAG_IS_DOWN) .. lowest .. GetString(FURYSQUALITYOFLIFE_AND_YOU_HAVE_NO_ORDINARY_REPAIR), "repair", "imp")
    else
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOUR_GEAR_IS_DOWN_TO) .. lowest .. GetString(FURYSQUALITYOFLIFE_AND_YOU_HAVE_NO_REPAIR_KITS), "repair", "imp")
    end
end

local function UseCrown(crown, first)
    RepairItemWithRepairKit(BAG_WORN, first, BAG_BACKPACK, crown[1].slot)
    busyUntil = GetGameTimeMilliseconds() + BUSY_MS
    QOL.Msg(GetString(FURYSQUALITYOFLIFE_USED_A_CROWN_REPAIR_KIT_EVERYTHING) .. (CountKits(crown) - 1) .. GetString(FURYSQUALITYOFLIFE_LEFT), "repair", "minor")
end

local function Run()
    local sv = QOL.SV()
    if not sv.repairKits or not WhereOk() then return end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end
    if GetGameTimeMilliseconds() < busyUntil then return end
    local worn, lowest = ToRepair(BAG_WORN, {}, 100)
    local bagged = {}
    if sv.repairBag then bagged, lowest = ToRepair(BAG_BACKPACK, {}, lowest) end
    if #worn == 0 and #bagged == 0 then return end
    local crown, plain = Kits()
    if #crown == 0 and #plain == 0 then
        WarnOut(lowest)
        return
    end
    warnedOut = false
    -- a Crown Repair Kit fixes everything worn at once; gear in the bag needs ordinary kits
    if #worn > 0 and #crown > 0 and (sv.repairCrownFirst or #plain == 0) then
        UseCrown(crown, worn[1].slot)
        worn = {}
        if #bagged == 0 or #plain == 0 then return end
    end
    local todo = {}
    for _, piece in ipairs(worn) do todo[#todo + 1] = piece end
    for _, piece in ipairs(bagged) do todo[#todo + 1] = piece end
    local repairedWorn, repairedBag = 0, 0
    for _, piece in ipairs(todo) do
        local kit = PickKit(plain, piece.bag, piece.slot)
        if not kit then break end
        RepairItemWithRepairKit(piece.bag, piece.slot, BAG_BACKPACK, kit.slot)
        kit.count = kit.count - 1
        if piece.bag == BAG_WORN then repairedWorn = repairedWorn + 1 else repairedBag = repairedBag + 1 end
    end
    busyUntil = GetGameTimeMilliseconds() + BUSY_MS
    local parts = {}
    if repairedWorn > 0 then parts[#parts + 1] = repairedWorn .. (repairedWorn == 1 and (GetString(FURYSQUALITYOFLIFE_PIECE)) or GetString(FURYSQUALITYOFLIFE_PIECES)) .. GetString(FURYSQUALITYOFLIFE_YOU_HAVE_ON) end
    if repairedBag > 0 then parts[#parts + 1] = repairedBag .. (repairedBag == 1 and (GetString(FURYSQUALITYOFLIFE_PIECE)) or GetString(FURYSQUALITYOFLIFE_PIECES)) .. GetString(FURYSQUALITYOFLIFE_IN_YOUR_BAG) end
    if #parts > 0 then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_REPAIRED) .. table.concat(parts, GetString(FURYSQUALITYOFLIFE_AND)) .. GetString(FURYSQUALITYOFLIFE_WITH_REPAIR_KITS) .. CountKits(plain) .. GetString(FURYSQUALITYOFLIFE_KITS_LEFT), "repair", "minor")
    end
    if repairedWorn < #worn then
        -- ran out of ordinary kits part way: a Crown Repair Kit does the rest of what you wear, else say so
        if #crown > 0 then
            zo_callLater(function() busyUntil = 0; Run() end, BUSY_MS + 100)
        else
            WarnOut(lowest)
        end
    elseif repairedWorn + repairedBag < #todo then
        WarnOut(lowest, #crown > 0)
    end
end

------------------------------------------------------------------------------
-- Repair at merchants: pay gold to repair everything, worn and in the bag.
------------------------------------------------------------------------------
local function OnOpenStore()
    if not QOL.SV().repairMerchant or not CanStoreRepair() then return end
    local cost = GetRepairAllCost()
    if cost <= 0 then return end
    if cost > GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_REPAIRING_EVERYTHING_HERE_COSTS) .. ZO_CommaDelimitNumber(cost) .. GetString(FURYSQUALITYOFLIFE_GOLD_MORE_THAN_YOU_CARRY), "repair", "imp")
        return
    end
    RepairAll()
    PlaySound(SOUNDS.INVENTORY_ITEM_REPAIR)
    QOL.Msg(GetString(FURYSQUALITYOFLIFE_REPAIRED_EVERYTHING_WORN_AND_IN_YOUR) .. ZO_CommaDelimitNumber(cost) .. GetString(FURYSQUALITYOFLIFE_GOLD), "repair", "minor")
end

-- Several events can come at once (each piece loses durability on its own): look once, shortly after.
local function RunSoon()
    EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
    EVENT_MANAGER:RegisterForUpdate(LATER_NAME, 500, function()
        EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
        Run()
    end)
end

local function OnCombatState(_, inCombat)
    if not inCombat then RunSoon() end
end

local function OnActivated()
    warnedOut = false
    local sv = QOL.SV()
    -- arriving in a dungeon, trial, arena, the Endless Archive or a battleground with no kits at all
    if sv.repairWarn and QOL.InInstance() then
        local crown, plain = Kits()
        if #crown == 0 and #plain == 0 then
            zo_callLater(function()
                QOL.OutOfKitsAlert()
                QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOU_HAVE_NO_REPAIR_KITS_IN))
            end, 5500)
        end
    end
    RunSoon()
end

function QOL.RefreshRepair()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Store", EVENT_OPEN_STORE)
    if QOL.SV().repairMerchant then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Store", EVENT_OPEN_STORE, OnOpenStore)
    end
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ALIVE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_REINCARNATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if not QOL.SV().repairKits then return end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, RunSoon)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DURABILITY_CHANGE)
    if QOL.SV().repairBag then
        -- gear you take off lands in the backpack: look again when the backpack changes
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, RunSoon)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ALIVE, RunSoon)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_REINCARNATED, RunSoon)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
    RunSoon()
end

function QOL.InitRepair()
    QOL.RefreshRepair()
end
