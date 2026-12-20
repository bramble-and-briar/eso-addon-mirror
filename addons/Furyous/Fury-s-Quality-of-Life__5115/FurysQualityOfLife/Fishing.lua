-- Fury's Quality of Life - fishing
-- Four comforts, each with its own switch:
--   Bite alert   a sound and a flash on screen the moment a fish is on the line
--   Right bait   when you look at a fishing hole, the bait that fits its water is chosen, and
--                of the baits that fit, the one you have the most of
--   Bag warning  a line and a sound when the bag is nearly full at a bite
--   Rare fish    a callout when a rare fish lands in the bag
--
-- How the bite is seen: the game uses up one bait at the moment a fish bites. The bait can be
-- in the backpack or in the craft bag, so it is watched two ways: the count of the chosen bait
-- is read several times a second, and bag changes of a bait are listened for. Either one
-- dropping by one while the game world is on screen (no menu open) is the bite.
-- /qol fishdebug prints what both see while it is on, to check this in game.

local QOL = FurysQualityOfLife

-- Which baits fit which water. Names as the English game shows them, in small letters.
local WATERS = {
    { id = "foul", name = GetString(FURYSQUALITYOFLIFE_FOUL), holes = { "foul", "oily" }, baits = { "crawlers", "fish roe" } },
    { id = "river", name = GetString(FURYSQUALITYOFLIFE_RIVER), holes = { "river" }, baits = { "insect parts", "shad" } },
    { id = "lake", name = GetString(FURYSQUALITYOFLIFE_LAKE), holes = { "lake" }, baits = { "guts", "minnow" } },
    { id = "salt", name = GetString(FURYSQUALITYOFLIFE_SALT), holes = { "saltwater", "salt water", "ocean" }, baits = { "worms", "chub" } },
    -- 2026.12.16: the New Life Festival holes in Shadowfen take any bait, so Simple Bait is used
    -- to save the good bait; without it, the bait you have the most of.
    { id = "newlife", name = GetString(FURYSQUALITYOFLIFE_NEW_LIFE), holes = { "new life" }, baits = {}, anyBait = true },
}
local ANY_WATER_BAIT = "simple bait"
-- 2026.12.16.02: a hole whose water is not known gets Simple Bait, which works in any water.
local UNKNOWN_WATER = { id = "unknown", name = GetString(FURYSQUALITYOFLIFE_UNKNOWN), holes = {}, baits = {} }

local function Plain(text)
    return zo_strlower(zo_strformat("<<1>>", text))
end

local function Contains(text, list)
    for _, word in ipairs(list) do
        if string.find(text, word, 1, true) then return true end
    end
    return false
end

local function WaterOf(holeName)
    local text = Plain(holeName)
    for _, water in ipairs(WATERS) do
        if Contains(text, water.holes) then return water end
    end
    return nil
end

------------------------------------------------------------------------------
-- Right bait
------------------------------------------------------------------------------
-- The bait to use for a water: of the baits that fit, the one with the most in the bag. With
-- none of them, Simple Bait if there is any. Returns lure index, name, count, isSimple.
-- For a water that takes any bait: Simple Bait first, then the bait with the most in the bag.
local function BestBait(water)
    local best, bestName, bestCount = nil, nil, 0
    local simple, simpleName, simpleCount = nil, nil, 0
    for index = 1, GetNumFishingLures() do
        local name, _, stack = GetFishingLureInfo(index)
        if stack > 0 then
            local text = Plain(name)
            if string.find(text, ANY_WATER_BAIT, 1, true) then
                simple, simpleName, simpleCount = index, name, stack
            elseif (water.anyBait or Contains(text, water.baits)) and stack > bestCount then
                best, bestName, bestCount = index, name, stack
            end
        end
    end
    if water.anyBait and simple then return simple, simpleName, simpleCount, false end
    if best then return best, bestName, bestCount, false end
    return simple, simpleName, simpleCount, true
end
QOL.BestBait = BestBait

local lookingAt = nil     -- the fishing hole under the crosshair, nil when there is none
local told = {}           -- chat lines already said this session, so none repeats

local function TellOnce(key, text)
    if told[key] then return end
    told[key] = true
    QOL.Msg(text, "fishing", "minor")
end

local function ChooseBait(holeName)
    local water = WaterOf(holeName)
    if not water then
        local index, name, count = BestBait(UNKNOWN_WATER)
        if not index then
            TellOnce("hole:" .. holeName, GetString(FURYSQUALITYOFLIFE_I_DON_T_KNOW_WHICH_BAIT) .. zo_strformat("<<1>>", holeName) .. GetString(FURYSQUALITYOFLIFE_AND_YOU_HAVE_NO_SIMPLE_BAIT))
        elseif GetFishingLure() ~= index then
            SetFishingLure(index)
            QOL.Msg(GetString(FURYSQUALITYOFLIFE_I_DON_T_KNOW_THE_WATER) .. zo_strformat("<<1>>", holeName) .. GetString(FURYSQUALITYOFLIFE_BAIT_SET_TO) .. zo_strformat("<<1>>", name) .. GetString(FURYSQUALITYOFLIFE_WHICH_WORKS_IN_ANY_WATER) .. count .. GetString(FURYSQUALITYOFLIFE_LEFT), "fishing", "minor")
        end
        return
    end
    local index, name, count, isSimple = BestBait(water)
    if not index then
        TellOnce("none:" .. water.id, GetString(FURYSQUALITYOFLIFE_NO_BAIT_FOR) .. QOL.Lower(water.name) .. GetString(FURYSQUALITYOFLIFE_WATER_IN_YOUR_BAG))
        return
    end
    if isSimple then
        TellOnce("simple:" .. water.id, GetString(FURYSQUALITYOFLIFE_NO) .. QOL.Lower(water.name) .. GetString(FURYSQUALITYOFLIFE_BAIT_IN_YOUR_BAG_SO_SIMPLE))
    end
    if GetFishingLure() ~= index then
        SetFishingLure(index)
        QOL.Msg(water.name .. GetString(FURYSQUALITYOFLIFE_WATER_BAIT_SET_TO) .. zo_strformat("<<1>>", name) .. " (" .. count .. GetString(FURYSQUALITYOFLIFE_LEFT), "fishing", "minor")
    end
end

-- When the crosshair was last on a fishing hole. A bite only counts shortly after that, so bait
-- or anything else leaving the bags somewhere else (a writ handed in, a sale) is never a bite.
local lastHole = nil
local FISHING_WINDOW = 90000   -- a cast waits well under a minute for its bite

local function AtFishingHole()
    return lastHole ~= nil and GetGameTimeMilliseconds() - lastHole <= FISHING_WINDOW
end

-- 1.0.10: the bait count is only read while you are at a fishing hole (it used to be read ten
-- times a second all day). The crosshair watcher below starts it; it stops itself.
local StartLureWatch

-- Runs a few times a second while the switch is on. The bait is chosen once each time the
-- crosshair lands on a fishing hole, so a bait picked by hand afterwards stays.
local function WatchCrosshair()
    local _, name, _, _, additionalInfo = GetGameCameraInteractableActionInfo()
    if additionalInfo ~= ADDITIONAL_INTERACT_INFO_FISHING_NODE or name == nil then
        lookingAt = nil
        return
    end
    lastHole = GetGameTimeMilliseconds()
    StartLureWatch()
    if not QOL.SV().fishBait then return end   -- only here to note the fishing hole
    if GetInteractionType() == INTERACTION_FISH then return end   -- line is out: leave the bait
    if lookingAt == name then return end
    lookingAt = name
    ChooseBait(name)
end
QOL.WatchCrosshair = WatchCrosshair

------------------------------------------------------------------------------
-- Bite alert
------------------------------------------------------------------------------
function QOL.FishAlert()
    QOL.Alert(GetString(FURYSQUALITYOFLIFE_FISH_ON_THE_LINE), QOL.SV().fishSound)
end

local debugOn = false
local lastAlert = 0       -- so the two ways of seeing one bite alert once

local function InWorld()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

local BAG_WARN_SLOTS = 5   -- "nearly full" means this many free slots or fewer
local bagWarned = false

local function Bite()
    local sv = QOL.SV()
    local now = GetGameTimeMilliseconds()
    if now - lastAlert < 2000 then return end
    lastAlert = now
    if sv.fishAlert then QOL.FishAlert() end
    if sv.fishBagWarn then
        local free = GetNumBagFreeSlots(BAG_BACKPACK)
        if free > BAG_WARN_SLOTS then
            bagWarned = false
        elseif not bagWarned then
            -- said once, and again only after the bag had room in between
            bagWarned = true
            if free == 0 then
                QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOUR_BAG_IS_FULL_THE_NEXT), "fishing", "imp")
            elseif free == 1 then
                QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOUR_BAG_IS_NEARLY_FULL_1), "fishing", "imp")
            else
                QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOUR_BAG_IS_NEARLY_FULL_2) .. free .. GetString(FURYSQUALITYOFLIFE_SLOTS_LEFT), "fishing", "imp")
            end
            PlaySound(SOUNDS.NEW_NOTIFICATION)
        end
    end
end

-- A rare fish landed in the backpack.
local function RareFish(bag, slot)
    local name = zo_strformat("<<1>>", GetItemName(bag, slot))
    QOL.Alert(GetString(FURYSQUALITYOFLIFE_RARE_FISH) .. name .. "!", QOL.SV().fishSound, 2500, "good")
    QOL.Msg(GetString(FURYSQUALITYOFLIFE_RARE_FISH_CAUGHT) .. GetItemLink(bag, slot) .. ".", "fishing", "minor")
end

-- Only the backpack and the craft bag, and only real item changes (the event filters below).
local function OnSlotUpdate(_, bag, slot, isNew, _, reason, stackCountChange)
    local itemType, specialType = GetItemType(bag, slot)
    local inWorld = InWorld()
    if isNew and bag == BAG_BACKPACK and inWorld and QOL.SV().fishRare
        and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH then
        RareFish(bag, slot)
    end
    if debugOn then
        QOL.Msg("Bag change: bag " .. bag .. ", item type " .. itemType .. ", count " .. tostring(stackCountChange) .. ", reason " .. tostring(reason)
            .. ", new " .. tostring(isNew) .. ", interaction " .. GetInteractionType() .. ", in world " .. tostring(inWorld))
    end
    if stackCountChange ~= -1 or not inWorld or not AtFishingHole() then return end
    -- One bait gone. 0.5.5: an emptied backpack slot no longer counts, because a writ handed in
    -- empties one too; the last bait of a stack is seen by WatchLure below.
    if itemType == ITEMTYPE_LURE then Bite() end
end

-- Reads the count of the chosen bait several times a second.
local watchedLure, watchedCount = nil, 0
local LURE_UPDATE = QOL.name .. "FishLure"
local lureWanted = false   -- a switch that needs the bait count is on
local lureRunning = false

local function StopLureWatch()
    if not lureRunning then return end
    lureRunning = false
    EVENT_MANAGER:UnregisterForUpdate(LURE_UPDATE)
end

local function WatchLure()
    if not debugOn and not AtFishingHole() then
        StopLureWatch()
        return
    end
    -- The bait watched so far, even when the game has just unselected it because it ran out.
    if watchedLure then
        local _, _, count = GetFishingLureInfo(watchedLure)
        count = count or 0
        if count ~= watchedCount then
            local inWorld, atHole = InWorld(), AtFishingHole()
            if debugOn then
                QOL.Msg("Bait count: " .. watchedCount .. " to " .. count .. ", interaction " .. GetInteractionType() .. ", in world " .. tostring(inWorld)
                    .. ", at a fishing hole " .. tostring(atHole))
            end
            if count == watchedCount - 1 and inWorld and atHole then Bite() end
        end
    end
    local lure = GetFishingLure()
    if not lure or lure == 0 then
        watchedLure = nil
        return
    end
    local _, _, count = GetFishingLureInfo(lure)
    watchedLure, watchedCount = lure, count or 0
end
QOL.WatchLure = WatchLure

StartLureWatch = function()
    if lureRunning or not lureWanted then return end
    lureRunning = true
    watchedLure = nil
    EVENT_MANAGER:RegisterForUpdate(LURE_UPDATE, 100, WatchLure)
    WatchLure()   -- note the bait count right away, before the line is cast
end

-- /qol fishdebug: prints every bag change until it is typed again or the UI reloads.
function QOL.FishDebug()
    debugOn = not debugOn
    QOL.RefreshFishing()
    if debugOn then
        QOL.Msg("Fishing check is on: every change in your bags and in your bait count is printed here. Catch a fish, then type /fqol fishdebug again to turn it off.")
    else
        QOL.Msg("Fishing check is off.")
    end
end

------------------------------------------------------------------------------
-- Switches
------------------------------------------------------------------------------
local BITE_EVENT = QOL.name .. "FishBite"
local BITE_BAGS = { [BITE_EVENT .. "Bag"] = BAG_BACKPACK, [BITE_EVENT .. "Craft"] = BAG_VIRTUAL }
local BAIT_UPDATE = QOL.name .. "FishBait"

-- Listens only for what is turned on.
function QOL.RefreshFishing()
    local sv = QOL.SV()
    for name in pairs(BITE_BAGS) do
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
    EVENT_MANAGER:UnregisterForUpdate(BAIT_UPDATE)
    StopLureWatch()
    lureWanted = sv.fishAlert or sv.fishBagWarn or debugOn
    if sv.fishAlert or sv.fishBagWarn or sv.fishRare or debugOn then
        for name, bag in pairs(BITE_BAGS) do
            EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
                REGISTER_FILTER_BAG_ID, bag,
                REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
        end
    end
    if debugOn then StartLureWatch() end   -- the check prints bait counts anywhere
    -- 1.0.29 (ESOUI best practice): the crosshair is only looked at out of combat (you can't
    -- fish in a fight). A combat listener stops and restarts the look.
    EVENT_MANAGER:UnregisterForEvent(BAIT_UPDATE, EVENT_PLAYER_COMBAT_STATE)
    if sv.fishBait or sv.fishAlert or sv.fishBagWarn or debugOn then
        lookingAt = nil
        EVENT_MANAGER:RegisterForEvent(BAIT_UPDATE, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
            EVENT_MANAGER:UnregisterForUpdate(BAIT_UPDATE)
            if not inCombat then EVENT_MANAGER:RegisterForUpdate(BAIT_UPDATE, 250, WatchCrosshair) end
        end)
        if not IsUnitInCombat("player") then
            EVENT_MANAGER:RegisterForUpdate(BAIT_UPDATE, 250, WatchCrosshair)
        end
    end
end

function QOL.InitFishing()
    QOL.RefreshFishing()
end
