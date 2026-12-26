-- shared
-- Skill lines (weapons, armor, guilds, world, crafting), and skill points spent and waiting.
-- The lines and their top ranks are listed in Data/Lines.lua. Ranks are saved as
--   c.lines = { ["Two Handed"] = 50, ... }   (0 = not started)
local CT = FurysCharacterTracker
local U = CT.Util

local function Rank(c, line)
    return math.min((c.lines or {})[line.name] or 0, line.max)
end

-- A line's English name is the key its rank is saved under and what the Excel export writes, so it
-- stays. This gives the name for the screen; an unknown name comes back as it is.
local LINE_IDS = {
    ["Two Handed"] = SI_FURYSCHARACTERTRACKER_LINE_TWO_HANDED, ["One Hand and Shield"] = SI_FURYSCHARACTERTRACKER_LINE_ONE_HAND_AND_SHIELD,
    ["Dual Wield"] = SI_FURYSCHARACTERTRACKER_LINE_DUAL_WIELD, ["Bow"] = SI_FURYSCHARACTERTRACKER_BOW,
    ["Destruction Staff"] = SI_FURYSCHARACTERTRACKER_LINE_DESTRUCTION_STAFF,
        ["Restoration Staff"] = SI_FURYSCHARACTERTRACKER_LINE_RESTORATION_STAFF,
    ["Light Armor"] = SI_FURYSCHARACTERTRACKER_LINE_LIGHT_ARMOR, ["Medium Armor"] = SI_FURYSCHARACTERTRACKER_LINE_MEDIUM_ARMOR,
    ["Heavy Armor"] = SI_FURYSCHARACTERTRACKER_LINE_HEAVY_ARMOR, ["Dark Brotherhood"] = SI_FURYSCHARACTERTRACKER_LINE_DARK_BROTHERHOOD,
    ["Fighters Guild"] = SI_FURYSCHARACTERTRACKER_LINE_FIGHTERS_GUILD, ["Mages Guild"] = SI_FURYSCHARACTERTRACKER_LINE_MAGES_GUILD,
    ["Psijic Order"] = SI_FURYSCHARACTERTRACKER_LINE_PSIJIC_ORDER, ["Thieves Guild"] = SI_FURYSCHARACTERTRACKER_LINE_THIEVES_GUILD,
    ["Undaunted"] = SI_FURYSCHARACTERTRACKER_LINE_UNDAUNTED, ["Assault"] = SI_FURYSCHARACTERTRACKER_LINE_ASSAULT,
    ["Excavation"] = SI_FURYSCHARACTERTRACKER_LINE_EXCAVATION, ["Soul Magic"] = SI_FURYSCHARACTERTRACKER_SOUL_MAGIC,
    ["Legerdemain"] = SI_FURYSCHARACTERTRACKER_LEGERDEMAIN, ["Vampire"] = SI_LIBFURY_W_VAMPIRE,
    ["Werewolf"] = SI_FURYSCHARACTERTRACKER_WEREWOLF, ["Blacksmithing"] = SI_FURYSCHARACTERTRACKER_BLACKSMITHING,
    ["Clothing"] = SI_FURYSCHARACTERTRACKER_CLOTHING, ["Woodworking"] = SI_FURYSCHARACTERTRACKER_WOODWORKING,
    ["Jewelry Crafting"] = SI_FURYSCHARACTERTRACKER_JEWELRY_CRAFTING, ["Alchemy"] = SI_FURYSCHARACTERTRACKER_ALCHEMY,
    ["Enchanting"] = SI_FURYSCHARACTERTRACKER_ENCHANTING, ["Provisioning"] = SI_FURYSCHARACTERTRACKER_PROVISIONING,
}
local function LineText(name)
    local id = LINE_IDS[name]
    if id then return GetString(id) end
    return name
end

-- Columns: one per skill line, and one per group that counts its maxed lines.
local columns = {}
for _, group in ipairs(CT.GROUPS) do
    for _, line in ipairs(group.lines) do
        local what = LineText(line.name)
        if line.name == "Assault" then
            what = GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_WAR_ASSAULT_SUPPORT_RANKS_WITH)
        end
        if line.name == "Excavation" then
            what = GetString(SI_FURYSCHARACTERTRACKER_ANTIQUITIES_EXCAVATION_SCRYING_RANKS_WITH_IT)
        end
        if line.keepPeak then
            what = LineText(line.name) .. GetString(SI_FURYSCHARACTERTRACKER_THE_GAME_HIDES_THIS_LINE_WHEN)
        end
        columns[#columns + 1] = { key = "line." .. line.name, title = line.short, width = 84, max = line.max,
                                  value = function(e) return (e.c.lines or {})[line.name] or 0 end,
                                  tip = what,
                                      head = string.format(GetString(SI_FURYSCHARACTERTRACKER_SKILL_LINE_RANK_THE_TOP_RANK), what,
                                          line.max) }
    end
    local count = #group.lines
    columns[#columns + 1] = {
        key = "group." .. group.id, title = group.short or group.title, width = 80, max = count,
        head = string.format(GetString(SI_FURYSCHARACTERTRACKER_HOW_MANY_OF_THE_SKILL_LINES),
                             group.title, count, group.title, group.title),
        value = function(e) return CT.Roster:MaxedInGroup(e.c, group) end,
        display = function(v) return U.Of(v, count) end,
        tip = function(e)
            local lines = {}
            for _, line in ipairs(group.lines) do
                lines[#lines + 1] = string.format("%s  %d / %d", LineText(line.name), Rank(e.c, line), line.max)
            end
            if group.id == "crafting" and CT.Roster:MaxedInGroup(e.c, group) >= count
               and (e.c.research or 0) >= (e.c.researchTotal or CT.RESEARCH_TOTAL) then
                lines[#lines + 1] = GetString(SI_FURYSCHARACTERTRACKER_GRANDMASTER_CRAFTER_ALL_7_LINES_MAXED)
            end
            return table.concat(lines, "\n")
        end }
end
columns[#columns + 1] = {
    key = "skillPoints", title = GetString(SI_FURYSCHARACTERTRACKER_SKILL_PTS), width = 76, max = CT.SKILL_POINTS_MAX,
        value = function(e) return e.c.skillPoints or 0 end,
    head = string.format(GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_EARNED_THE_MOST_A_CHARACTER_CAN), CT.SKILL_POINTS_MAX),
    tip = function(e)
        return string.format(GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_EARNED_OF_NOT_ASSIGNED), e.c.skillPoints or 0,
            CT.SKILL_POINTS_MAX, e.c.unspent or "?")
    end }
columns[#columns + 1] = {
    key = "unspent", title = GetString(SI_FURYSCHARACTERTRACKER_UNASSIGNED), width = 92, value = function(e) return e.c.unspent or 0 end,
    dim = function(v) return v == 0 end, display = function(v) return v == 0 and "-" or U.Whole(v) end,
    head = GetString(SI_FURYSCHARACTERTRACKER_UNASSIGNED_SKILL_POINTS_THIS_CHARACTER_HAS),
    tip = function(e) return (e.c.unspent or 0) == 0 and (GetString(SI_FURYSCHARACTERTRACKER_EVERY_SKILL_POINT_IS_SPENT))
        or (e.c.unspent == 1 and GetString(SI_FURYSCHARACTERTRACKER_N1_SKILL_POINT_WAITING_TO_BE_SPENT)
            or string.format(GetString(SI_FURYSCHARACTERTRACKER_N_SKILL_POINTS_WAITING_TO_BE_SPENT), e.c.unspent)) end }

-- Game only

-- Skill lines on the board: current rank, 0 if not discovered. Vampire and Werewolf vanish from
-- the skill list when cured, so those keep the best rank ever seen.
local function ReadLines(c)
    local previous, lines = c.lines or {}, {}
    for _,
            skillType in ipairs({ SKILL_TYPE_WEAPON, SKILL_TYPE_ARMOR, SKILL_TYPE_WORLD, SKILL_TYPE_GUILD, SKILL_TYPE_AVA,
                SKILL_TYPE_TRADESKILL }) do
        for lineIndex = 1, GetNumSkillLines(skillType) do
            local lineId = GetSkillLineId(skillType, lineIndex)
            -- By ID on every game language; by its English name for a line this version has no ID for.
            local name = CT.SKILL_LINE_IDS[lineId] or U.Plain(GetSkillLineNameById(lineId))
            if CT.LINE_BY_NAME[name] then
                local rank, _, _, isDiscovered = GetSkillLineDynamicInfo(skillType, lineIndex)
                lines[name] = isDiscovered and rank or 0
            end
        end
    end
    for lineName, def in pairs(CT.LINE_BY_NAME) do
        if def.keepPeak and previous[lineName] then
            lines[lineName] = math.max(lines[lineName] or 0, previous[lineName])
        end
    end
    c.lines = lines
end

-- Points spent on every skill plus the ones not spent yet. Asks the game's own skill data (what the
-- Skills window uses for respec), so morphs, passive ranks, free auto-granted skills and subclass
-- lines are all counted the way the game counts them.
local function ReadSkillPoints(c)
    local spent = 0
    -- These loops hand back (index, data), like ipairs.
    for _, skillTypeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, skillLineData in skillTypeData:SkillLineIterator() do
            for _, skillData in skillLineData:SkillIterator() do
                spent = spent + skillData:GetPointAllocator():GetNumPointsAllocated()
            end
        end
    end
    c.unspent = GetAvailableSkillPoints()
    -- Nothing spent means the skill data is not ready yet: keep the last good number.
    if spent > 0 then c.skillPoints = spent + c.unspent end
end

CT.Track({
    id = "skills",
    read = function(c)
        ReadLines(c)
        ReadSkillPoints(c)
    end,
    events = { EVENT_SKILL_RANK_UPDATE, EVENT_SKILL_LINE_ADDED, EVENT_SKILL_POINTS_CHANGED },
    columns = columns,
    summary = function(e)
        local P = CT.Trackers.Progress
        local items = { P(GetString(SI_LIBFURY_W_SKILL_POINTS), e.c.skillPoints, CT.SKILL_POINTS_MAX),
            { GetString(SI_FURYSCHARACTERTRACKER_NOT_ASSIGNED), tostring(e.c.unspent or "-") } }
        for _, group in ipairs(CT.GROUPS) do
            if group.id == "crafting" then
                items[#items + 1] = P(GetString(SI_FURYSCHARACTERTRACKER_CRAFTING_LINES_AT_50), CT.Roster:MaxedInGroup(e.c, group),
                    #group.lines)
            end
        end
        return items
    end,
    sections = function(e)
        local sections = {}
        for _, group in ipairs(CT.GROUPS) do
            local items = {}
            for _, line in ipairs(group.lines) do
                items[#items + 1] = CT.Trackers.Progress(LineText(line.name), Rank(e.c, line), line.max)
            end
            sections[#sections + 1] = { title = string.format(GetString(SI_FURYSCHARACTERTRACKER_OF_MAXED), group.title,
                CT.Roster:MaxedInGroup(e.c, group), #group.lines),
                                        items = items }
        end
        return sections
    end,
    export = (function()
        local list = { { "Skill points", function(e) return e.c.skillPoints end }, { "Unassigned", function(e) return e.c.unspent end } }
        for _, group in ipairs(CT.GROUPS) do
            for _, line in ipairs(group.lines) do
                list[#list + 1] = { line.name, function(e) return Rank(e.c, line) end }
            end
        end
        return list
    end)(),
})
