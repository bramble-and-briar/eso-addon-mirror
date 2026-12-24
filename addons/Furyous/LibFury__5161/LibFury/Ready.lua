-- "Before the pull", one Command Center tile for the role toolsets (Healer, Tank), registered by the
-- first one that asks.

local L = LibFury

local R = {}
L.Ready = R
local FOOD_MIN, FOOD_MAX = 20 * 60, 3 * 60 * 60   -- food and drink last 30 min to 2 h
local FOOD_LOW = 10 * 60                            -- less left than this: eat again before the pull
local STARS_FROM = 160                              -- champion points earned before empty slots count

local function Waiting()
    if IsUnitInCombat("player") then return false end
    local status = GetActivityFinderStatus()
    if status == ACTIVITY_FINDER_STATUS_QUEUED or status == ACTIVITY_FINDER_STATUS_READY_CHECK
       or status == ACTIVITY_FINDER_STATUS_FORMING_GROUP then
        return true
    end
    return IsUnitGrouped("player") and (IsUnitInDungeon("player") or IsPlayerInRaid())
end

-- Buffs that raise experience gained last as long as food and some come from a drink, but they are not
-- food.
local XP_BUFFS = {
    [64210] = true, [66776] = true, [77123] = true,
    [85501] = true, [85502] = true, [85503] = true,
    [88445] = true, [89683] = true, [91369] = true,
}
R.XP_BUFFS = XP_BUFFS

-- Only added: your longest food or drink. Returns the seconds left and its name as the game
-- writes it, or nil. One reader for every Fury addon.
function R.Food()
    local now, best, bestName = GetFrameTimeSeconds(), nil, nil
    for i = 1, GetNumBuffs("player") do
        local name, started, ends, _, _, _, _, effectType, _, _, abilityId = GetUnitBuffInfo("player", i)
        local length = ends - started
        if effectType == BUFF_EFFECT_TYPE_BUFF and length >= FOOD_MIN and length <= FOOD_MAX and ends > now
           and not XP_BUFFS[abilityId] then
            if not best or ends - now > best then best, bestName = ends - now, name end
        end
    end
    if best then return best, zo_strformat(SI_ABILITY_NAME, bestName) end
end

-- Seconds left on your longest food or drink, or nil.
local function FoodLeft()
    return (R.Food())
end

-- Empty slots on the bars you use (a bar with no skill at all, like a one-bar build's back bar, is left out).
local function EmptySkillSlots()
    local empty = 0
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local n = 0
        for slot = 3, 8 do   -- lean-ok: counts the empty slots, searches for nothing
            if GetSlotBoundId(slot, bar) == 0 then n = n + 1 end
        end
        if n < 6 then empty = empty + n end
    end
    return empty
end

local function EmptyStars()
    if GetPlayerChampionPointsEarned() < STARS_FROM then return 0 end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    local empty = 0
    for slot = first, last do
        if GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) == 0 then empty = empty + 1 end
    end
    return empty
end

-- What is missing right now: a list of short lines (empty while nothing needs you or you aren't waiting).
function R:Missing()
    local list = {}
    if not Waiting() then return list end
    local left = FoodLeft()
    if not left then
        list[#list + 1] = GetString(SI_LIBFURY_READY_NO_FOOD)
    elseif left < FOOD_LOW then
        list[#list + 1] = zo_strformat(GetString(SI_LIBFURY_READY_FOOD_LOW), math.ceil(left / 60))
    end
    if select("#", GetUnitActiveMundusStoneBuffIndices("player")) == 0 then
        list[#list + 1] = GetString(SI_LIBFURY_READY_NO_MUNDUS)
    end
    local skills = EmptySkillSlots()
    if skills > 0 then list[#list + 1] = zo_strformat(GetString(SI_LIBFURY_READY_EMPTY_SKILLS), skills) end
    local stars = EmptyStars()
    if stars > 0 then list[#list + 1] = zo_strformat(GetString(SI_LIBFURY_READY_EMPTY_STARS), stars) end
    -- Lines from other Fury addons (R:Add), in the order of their ids
    local ids = {}
    for id in pairs(R.more) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        -- Called plainly (no pcall, a code rule)
        local line = R.more[id]()
        if type(line) == "string" and line ~= "" then list[#list + 1] = line end
    end
    return list
end

-- Another Fury addon adds a check of its own. fn() is asked only while you wait for a pull (see
-- Waiting) and returns one short line, or nil when all is well.
R.more = {}
function R:Add(id, fn)
    if type(id) == "string" and type(fn) == "function" then R.more[id] = fn end
end

function R:Tile(cc, addonName)
    if self.tiled then return end
    self.tiled = true
    cc:RegisterTile({
        id = "LibFury.beforePull",
        addon = addonName,
        name = GetString(SI_LIBFURY_READY_NAME),
        glyph = "EsoUI/Art/LFG/LFG_indexIcon_dungeon_up.dds",
        essential = true,
        order = 5,
        count = function() return #R:Missing(), "warn" end,
        line = function()
            if not Waiting() then return GetString(SI_LIBFURY_READY_NOT_NOW) end
            local list = R:Missing()
            if #list == 0 then return GetString(SI_LIBFURY_READY_ALL_SET) end
            return table.concat(list, "; ")
        end,
        tip = GetString(SI_LIBFURY_READY_TIP),
    })
end
