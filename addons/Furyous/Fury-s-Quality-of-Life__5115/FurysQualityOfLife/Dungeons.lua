-- Fury's Quality of Life - Dungeon A to Z
-- Idea from DungeonOrder by KrykiZZ (credited in the settings, README and ESOUI page). Our own code.
--
-- The game sorts the dungeon list of the group finder once, when the UI loads. With the switch
-- on, the normal and veteran dungeon lists are put in A to Z order by the game's own dungeon
-- names, so it works in every game language. Random dungeon entries stay at the top, as they
-- are now. With the switch off again, the game's own order comes back.
-- A second switch shows dungeons that come with a DLC or chapter in gold.
-- A third (2026.12.08.15) adds "(daily)" after today's three pledges (Pledges.lua).

local QOL = FurysQualityOfLife

local GOLD = "|c" .. QOL.Theme.HEX.GOLD
local DAILY = "|c66B2FF"   -- light blue; the word "(daily)" carries it, not the color
local ACTIVITY_TYPES = { LFG_ACTIVITY_DUNGEON, LFG_ACTIVITY_MASTER_DUNGEON }

local gameOrder = {}     -- activityType -> the game's own list order, kept to put it back
local wrapped = false    -- the list row setup was wrapped for the gold names

local function Lists()
    return ZO_ACTIVITY_FINDER_ROOT_MANAGER.sortedLocationsData
end

local function SortName(location)
    return zo_strlower(location:GetRawName() or "")
end

local function AtoZ(a, b)
    if a:GetEntryType() ~= b:GetEntryType() then
        return a:GetEntryType() < b:GetEntryType()   -- random dungeon entries stay first
    end
    return SortName(a) < SortName(b)
end

-- Does this dungeon come with a DLC or chapter? Base game dungeons need no collectible.
local function IsDlc(location)
    local id = location.requiredCollectible
    if id == nil or id == 0 then return false end
    local categoryType = GetCollectibleCategoryType(id)
    return categoryType == COLLECTIBLE_CATEGORY_TYPE_DLC or categoryType == COLLECTIBLE_CATEGORY_TYPE_CHAPTER
end

local function ApplyOrder()
    local lists = Lists()
    if not lists then return end
    for _, activityType in ipairs(ACTIVITY_TYPES) do
        local list = lists[activityType]
        if list then
            if not gameOrder[activityType] and #list > 0 then
                gameOrder[activityType] = {}
                for i, location in ipairs(list) do gameOrder[activityType][i] = location end
            end
            if QOL.SV().dungeonSort then
                table.sort(list, AtoZ)
            elseif gameOrder[activityType] then
                for i, location in ipairs(gameOrder[activityType]) do list[i] = location end
            end
        end
    end
end

-- Gold names: wraps the setup of one dungeon row of the keyboard list. The game's own setup
-- runs first; only the name's color changes, and only for dungeons that aren't locked.
local function WrapRows()
    if wrapped then return end
    local info = DUNGEON_FINDER_KEYBOARD.navigationTree.templateInfo["ZO_ActivityFinderTemplateNavigationEntry_Keyboard"]
    wrapped = true
    local gameSetup = info.setupFunction
    info.setupFunction = function(node, control, data, open)
        gameSetup(node, control, data, open)
        if not data.IsLocked then return end
        local sv = QOL.SV()
        local text = data:GetNameKeyboard()
        local changed = false
        if sv.dungeonDlcGold and not data:IsLocked() and IsDlc(data) then
            text = GOLD .. text .. "|r"
            changed = true
        end
        if sv.dungeonDaily and data.GetZoneId and QOL.IsTodaysPledge(data) then
            text = text .. " " .. DAILY .. GetString(FURYSQUALITYOFLIFE_DAILY) .. "|r"
            changed = true
        end
        if changed then control.text:SetText(text) end
    end
end

local function RefreshView()
    if DUNGEON_FINDER_KEYBOARD.fragment:IsShowing() then
        DUNGEON_FINDER_KEYBOARD:RefreshView()
    end
end

function QOL.RefreshDungeons()
    local sv = QOL.SV()
    if sv.dungeonSort or next(gameOrder) then ApplyOrder() end
    if sv.dungeonDlcGold or sv.dungeonDaily then WrapRows() end
    RefreshView()
end

function QOL.InitDungeons()
    local sv = QOL.SV()
    if sv.dungeonSort then ApplyOrder() end
    if sv.dungeonDlcGold or sv.dungeonDaily then WrapRows() end
end
