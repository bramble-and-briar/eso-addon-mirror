-- This addon's tile in Fury's Command Center (an optional addon): one light for anything in
-- this addon that needs you. It looks only at the features you turned on:
--   queue alert on:           a group finder queue is waiting for you to accept
--   fishing alert or bait on: no bait left in your bag
--   lock buttons on:          something you are wearing is not locked
-- A second tile, "Combat log on", lights while the game's combat log records.
-- The Command Center counts it every few seconds. Without it installed, nothing here runs.
local QOL = FurysQualityOfLife
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local ADDON = QOL.Theme.MENU_NAME

local function UnlockedWorn()
    local n = 0
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if CanItemBePlayerLocked(BAG_WORN, slot) and not IsItemPlayerLocked(BAG_WORN, slot) then n = n + 1 end
    end
    return n
end

local function BaitLeft()
    local n = 0
    for index = 1, GetNumFishingLures() do
        local _, _, stack = GetFishingLureInfo(index)
        n = n + (stack or 0)
    end
    return n
end

-- What needs you right now: a list of short lines, and the most urgent level.
local function Needs()
    local sv = QOL.SV()
    local list, level = {}, "warn"
    if sv.queueAlert and GetActivityFinderStatus() == ACTIVITY_FINDER_STATUS_READY_CHECK then
        list[#list + 1] = "Your queue is ready: accept it"
        level = "bad"
    end
    if (sv.fishAlert or sv.fishBait) and BaitLeft() == 0 then
        list[#list + 1] = "No fishing bait left in your bag"
    end
    if sv.lockButtons then
        local n = UnlockedWorn()
        if n > 0 then list[#list + 1] = string.format("%d worn %s not locked", n, n == 1 and "item is" or "items are") end
    end
    return list, level
end

CC:RegisterTile({
    id = "FurysQualityOfLife.attention",
    addon = ADDON,
    name = "Quality of Life needs you",
    glyph = "EsoUI/Art/Crafting/enchantment_tabIcon_deconstruction_up.dds",
    order = 10,
    count = function()
        local list, level = Needs()
        return #list, level
    end,
    line = function()
        local list = Needs()
        if #list == 0 then return "Nothing needs you" end
        return table.concat(list, "; ")
    end,
    tip = "One light for anything in this addon that needs you, from the features you turned on: a queue waiting for you to accept (queue alert), no bait left (fishing alert or right bait), and worn gear that isn't locked (lock buttons). Click to open the settings.",
    open = function() QOL.OpenSettings() end,
})

CC:RegisterTile({
    id = "FurysQualityOfLife.combatLog",
    addon = ADDON,
    name = "Combat log on",
    glyph = "EsoUI/Art/MainMenu/menuBar_journal_up.dds",
    order = 20,
    count = function()
        if IsEncounterLogEnabled() then return 1, "good" end
        return 0
    end,
    line = function()
        if IsEncounterLogEnabled() then return "The combat log is recording" end
        return "The combat log is off"
    end,
    tip = "Lights while the game's combat log (/encounterlog) is recording, however it was started. Click to open the settings, where Combat log on/off turns it off.",
    open = function() QOL.OpenSettings() end,
})

-- 2026.12.13.10: the Auto invite tile (ON / FULL / OFF). LibFury registers it once, for whichever
-- Fury addon that shows Auto invite asks first (this one or Fury's Guild Toolset).
LibFury.Invite:Tile(CC, ADDON)
