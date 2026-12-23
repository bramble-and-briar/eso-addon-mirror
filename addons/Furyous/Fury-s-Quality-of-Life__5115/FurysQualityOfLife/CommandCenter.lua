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
        list[#list + 1] = GetString(SI_FURYSQUALITYOFLIFE_YOUR_QUEUE_IS_READY_ACCEPT_IT)
        level = "bad"
    end
    if (sv.fishAlert or sv.fishBait) and BaitLeft() == 0 then
        list[#list + 1] = GetString(SI_FURYSQUALITYOFLIFE_NO_FISHING_BAIT_LEFT_IN_YOUR)
    end
    if sv.lockButtons then
        local n = UnlockedWorn()
        if n == 1 then list[#list + 1] = GetString(SI_FURYSQUALITYOFLIFE_N1_WORN_ITEM_IS_NOT_LOCKED)
        elseif n > 1 then list[#list + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_N_WORN_ITEMS_ARE_NOT_LOCKED), n) end
    end
    return list, level
end

CC:RegisterTile({
    id = "FurysQualityOfLife.attention",
    addon = ADDON,
    name = GetString(SI_FURYSQUALITYOFLIFE_QUALITY_OF_LIFE_NEEDS_YOU),
    glyph = "EsoUI/Art/Crafting/enchantment_tabIcon_deconstruction_up.dds",
    order = 10,
    count = function()
        local list, level = Needs()
        return #list, level
    end,
    line = function()
        local list = Needs()
        if #list == 0 then return GetString(SI_FURYSQUALITYOFLIFE_NOTHING_NEEDS_YOU) end
        return table.concat(list, "; ")
    end,
    tip = GetString(SI_FURYSQUALITYOFLIFE_ONE_LIGHT_FOR_ANYTHING_IN_THIS),
    -- 2026.12.21.02 (Albert, C5): the window that fits what lights it: a ready queue opens the
    -- Group menu, no bait or unlocked gear the inventory (your bait and your worn gear are there)
    open = function()
        local sv = QOL.SV()
        if sv.queueAlert and GetActivityFinderStatus() == ACTIVITY_FINDER_STATUS_READY_CHECK then
            MAIN_MENU_KEYBOARD:ShowScene("groupMenuKeyboard")
        elseif #(Needs()) > 0 then
            MAIN_MENU_KEYBOARD:ShowScene("inventory")
        else
            QOL.OpenSettings()
        end
    end,
})

CC:RegisterTile({
    id = "FurysQualityOfLife.combatLog",
    addon = ADDON,
    name = GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_ON),
    glyph = "EsoUI/Art/MainMenu/menuBar_journal_up.dds",
    order = 20,
    count = function()
        if IsEncounterLogEnabled() then return 1, "good" end
        return 0
    end,
    line = function()
        if IsEncounterLogEnabled() then return GetString(SI_FURYSQUALITYOFLIFE_THE_COMBAT_LOG_IS_RECORDING) end
        return GetString(SI_FURYSQUALITYOFLIFE_THE_COMBAT_LOG_IS_OFF)
    end,
    tip = GetString(SI_FURYSQUALITYOFLIFE_LIGHTS_WHILE_THE_GAME_S_COMBAT),
    open = function() QOL.OpenSettings() end,
})

-- 2026.12.20.05: groups in the Group finder window for a watched place that still need your role.
CC:RegisterTile({
    id = "FurysQualityOfLife.groupFinder",
    addon = ADDON,
    name = GetString(SI_FURYSQUALITYOFLIFE_GF_CC_NAME),
    glyph = "EsoUI/Art/LFG/LFG_indexIcon_groupFinder_up.dds",
    order = 30,
    count = function()
        local n = QOL.GroupFinderWatchedOpen()
        return n, "good"
    end,
    line = function()
        local n, lines = QOL.GroupFinderWatchedOpen()
        if n == 0 then return GetString(SI_FURYSQUALITYOFLIFE_GF_CC_NONE) end
        return table.concat(lines, "; ")
    end,
    tip = GetString(SI_FURYSQUALITYOFLIFE_GF_CC_TIP),
    -- 2026.12.21.02 (Albert, C5): the Group menu, where the Group Finder is
    open = function() MAIN_MENU_KEYBOARD:ShowScene("groupMenuKeyboard") end,
})

-- 2026.12.13.10: the Auto invite tile (ON / FULL / OFF). LibFury registers it once, for whichever
-- Fury addon that shows Auto invite asks first (this one or Fury's Guild Toolset).
LibFury.Invite:Tile(CC, ADDON)
