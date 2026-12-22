-- This addon's tile in Fury's Command Center (an optional addon): "resist over cap". Out of
-- combat it tells you when your physical or spell resistance is clearly past the cap of 33,100,
-- so those stats are wasted and could go somewhere else. A gear check before a dungeon.
-- The Command Center counts it every few seconds and hides in combat. Without it installed,
-- nothing here runs.
local TT = FurysTankTools
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local ADDON = TT.Theme.MENU_NAME

local function Over()
    local list = {}
    local physical, spell, margin = TT.ResistWaste()
    if physical > margin then
        list[#list + 1] = string.format(GetString(FURYSTANKTOOLS_PHYSICAL_RESIST_IS_OVER_THE_CAP), LibFury.Num(physical))
    end
    if spell > margin then
        list[#list + 1] = string.format(GetString(FURYSTANKTOOLS_SPELL_RESIST_IS_OVER_THE_CAP), LibFury.Num(spell))
    end
    return list
end

CC:RegisterTile({
    id = "FurysTankTools.resistCap",
    addon = ADDON,
    name = GetString(FURYSTANKTOOLS_RESIST_OVER_CAP),
    glyph = "EsoUI/Art/LFG/LFG_tank_up.dds",
    order = 10,
    count = function()
        return #Over(), "warn"
    end,
    line = function()
        local list = Over()
        if #list == 0 then return GetString(FURYSTANKTOOLS_BOTH_RESISTANCES_ARE_AT_OR_UNDER) end
        return table.concat(list, "; ")
    end,
    tip = GetString(FURYSTANKTOOLS_LIGHTS_UP_WHEN_YOUR_PHYSICAL_OR),
    open = function() TT.OpenSettings() end,
})

-- 2026.12.21.02 (Command Center review B1): the "Before the pull" tile, shared with Healer
-- Toolset through LibFury (food, mundus, empty skill and champion slots, only while you queue or
-- are grouped in a dungeon or trial). Registered once, by whichever toolset asks first.
LibFury.Ready:Tile(CC, ADDON)
