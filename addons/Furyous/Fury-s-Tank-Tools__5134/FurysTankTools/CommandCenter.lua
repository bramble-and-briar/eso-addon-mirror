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
        list[#list + 1] = string.format("Physical resist is %s over the cap", ZO_CommaDelimitNumber(physical))
    end
    if spell > margin then
        list[#list + 1] = string.format("Spell resist is %s over the cap", ZO_CommaDelimitNumber(spell))
    end
    return list
end

CC:RegisterTile({
    id = "FurysTankTools.resistCap",
    addon = ADDON,
    name = "Resist over cap",
    glyph = "EsoUI/Art/LFG/LFG_tank_up.dds",
    order = 10,
    count = function()
        return #Over(), "warn"
    end,
    line = function()
        local list = Over()
        if #list == 0 then return "Both resistances are at or under the cap" end
        return table.concat(list, "; ")
    end,
    tip = "Lights up when your physical or spell resistance is more than 1,000 past the cap of 33,100 (50% less damage). Past the cap the extra resistance does nothing, so those stats could go somewhere else. Click to open the settings.",
    open = function() TT.OpenSettings() end,
})
