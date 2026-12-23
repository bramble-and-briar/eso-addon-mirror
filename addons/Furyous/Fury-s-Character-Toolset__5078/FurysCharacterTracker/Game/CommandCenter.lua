-- This addon's tiles in Fury's Command Center (an optional addon): daily crafting writs still
-- open on your characters, and the account's daily endeavors still to do (on at install), and
-- since 1.9.7 "Ready for you": free research slots, riding lessons, daily rewards, unspent skill
-- points and weeklies left, in one number (off until you turn it on). 1.9.16: research and
-- riding timers of every character for the "Coming up" list on the Command Center's Bridge tab
-- (at the end of this file). The Command Center
-- counts them every few seconds and shows them on its strip and on this addon's card.
-- Without the Command Center installed, nothing here runs.
local CT = FurysCharacterTracker
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local U = CT.Util
local Daily = CT.Daily
local ADDON = CT.Theme.MENU_NAME

local RECENT_DAYS = 14   -- a craft counts for a character when it did that writ in the last two weeks

------------------------------------------------------------------------------
-- D2a: writs open today. A character's writs count for the crafts it did in the last two weeks
-- (the same rule the Daily tab uses), and only on the account you are logged in on.
------------------------------------------------------------------------------
local function OpenWrits()
    local list, total = {}, 0
    if not CT.sv then return list, total end
    local now = GetTimeStamp()
    local world = CT.home and CT.home.world
    local since = now - RECENT_DAYS * 86400
    for _, e in ipairs(CT.Roster:List(nil, nil, CT.sv)) do
        local open = {}
        for _, def in ipairs(Daily.CRAFTS) do
            local entry = (e.c.writs or {})[def.craft]
            if entry and (entry.at or 0) >= since and Daily.State(e.c, def.craft, world, now) ~= Daily.DONE then
                open[#open + 1] = U.CraftShort(def.short)
            end
        end
        if #open > 0 then
            list[#list + 1] = { name = e.name, crafts = open }
            total = total + #open
        end
    end
    return list, total
end

CC:RegisterTile({
    id = "FurysCharacterTracker.writs",
    addon = ADDON,
    name = GetString(SI_FURYSCHARACTERTRACKER_WRITS_OPEN_TODAY),
    glyph = "EsoUI/Art/Inventory/inventory_tabIcon_crafting_up.dds",
    essential = true,
    order = 10,
    -- 2026.12.21.02 (Albert, C4): the number is characters, not writs (6 alts x 7 crafts showed 42)
    count = function() return #(OpenWrits()), "warn" end,
    line = function()
        local list, total = OpenWrits()
        if total == 0 then return GetString(SI_FURYSCHARACTERTRACKER_ALL_WRITS_DONE_TODAY) end
        if total == 1 then return GetString(SI_FURYSCHARACTERTRACKER_N1_WRIT_OPEN_ON_1_CHARACTER) end
        if #list == 1 then return string.format(GetString(SI_FURYSCHARACTERTRACKER_N_WRITS_OPEN_ON_1_CHARACTER), total) end
        return string.format(GetString(SI_FURYSCHARACTERTRACKER_N_WRITS_OPEN_ON_N_CHARACTERS), total, #list)
    end,
    tip = function()
        local list = OpenWrits()
        if #list == 0 then return GetString(SI_FURYSCHARACTERTRACKER_DAILY_CRAFTING_WRITS_NOT_DONE_YET) end
        local lines = { GetString(SI_FURYSCHARACTERTRACKER_WRITS_NOT_DONE_YET_TODAY) }
        for _, row in ipairs(list) do lines[#lines + 1] = row.name .. ": " .. table.concat(row.crafts, ", ") end
        lines[#lines + 1] = GetString(SI_FURYSCHARACTERTRACKER_CLICK_TO_OPEN_THE_DAILY_TAB)
        return table.concat(lines, "\n")
    end,
    open = function() CT.Window:Show("daily") end,
})

------------------------------------------------------------------------------
-- D2b: the account's daily endeavors still to do today
------------------------------------------------------------------------------
-- done, total, or nil when never read / reset since the last read.
local function Endeavors()
    local saved = CT.sv and (CT.sv.account or {}).challenges
    if not saved then return nil end
    local p = U.Split(saved.daily or "", ";")
    local done, total, resetAt = tonumber(p[1]), tonumber(p[2]), tonumber(p[3]) or 0
    if not total or total == 0 then return nil end
    if resetAt > 0 and resetAt <= GetTimeStamp() then return nil end
    return done, total
end

CC:RegisterTile({
    id = "FurysCharacterTracker.dailies",
    addon = ADDON,
    name = GetString(SI_FURYSCHARACTERTRACKER_DAILY_ENDEAVORS_LEFT),
    glyph = "EsoUI/Art/MainMenu/menuBar_journal_up.dds",
    -- 2026.12.21.02 (Albert, C3): no longer on at install (Command Center keeps it on where it was)
    order = 20,
    count = function()
        local done, total = Endeavors()
        if not done then return 0 end
        return total - done, "warn"
    end,
    line = function()
        local done, total = Endeavors()
        if not done then return GetString(SI_FURYSCHARACTERTRACKER_DAILY_ENDEAVORS_NOT_READ_YET_TODAY) end
        if done >= total then return string.format(GetString(SI_FURYSCHARACTERTRACKER_ALL_DAILY_ENDEAVORS_DONE), total) end
        return string.format(GetString(SI_FURYSCHARACTERTRACKER_OF_DAILY_ENDEAVORS_LEFT), total - done, total)
    end,
    tip = GetString(SI_FURYSCHARACTERTRACKER_THE_ACCOUNT_S_DAILY_ENDEAVORS_CHALLENGES),
    open = function() CT.Window:Show("daily") end,
})

------------------------------------------------------------------------------
-- 1.9.7: "Ready for you", one number for five things, each on its own line in the hover text.
-- On the account you are logged in on (the one you can act on):
--   research   characters with a free research slot (a finished timer frees its slot), the
--              same "needs you" as the research timers window
--   riding     characters whose next riding lesson can be bought now
--   rewards    the daily random rewards (dungeon, battleground, Tales of Tribute) still waiting
--              on the character you are on (they only count for the one you play)
--   skill pts  characters with skill points not assigned yet
--   weeklies   weekly endeavors left, and the weekly trial and arena with no score this week
-- Starts turned off on the strip.
------------------------------------------------------------------------------
local REWARDS = { { id = "dungeon", what = GetString(SI_FURYSCHARACTERTRACKER_RANDOM_DUNGEON) }, { id = "battleground", what = GetString(SI_FURYSCHARACTERTRACKER_BATTLEGROUND) },
                  { id = "tribute", what = zo_strformat("<<1>>", GetString(SI_ACTIVITY_FINDER_CATEGORY_TRIBUTE)) } }
local BOARDS = { { id = "trial", what = GetString(SI_FURYSCHARACTERTRACKER_WEEKLY_TRIAL) }, { id = "arena", what = GetString(SI_FURYSCHARACTERTRACKER_WEEKLY_ARENA) } }

-- One saved weekly board for the account: nil when never read or its week is over, else { score =, name = }.
local function Board(id, now)
    local text = ((CT.sv.account or {}).weekly or {})[id]
    if not text then return nil end
    local p = U.Split(text, ";")
    if (tonumber(p[1]) or 0) <= now then return nil end
    return { score = tonumber(p[2]) or 0, name = p[6] or "" }
end

-- Weekly endeavors left, or nil when not read since the reset.
local function WeeklyEndeavorsLeft(now)
    local saved = (CT.sv.account or {}).challenges
    local p = U.Split(saved and saved.weekly or "", ";")
    local done, total, resetAt = tonumber(p[1]), tonumber(p[2]), tonumber(p[3]) or 0
    if not done or not total or total == 0 then return nil end
    if resetAt > 0 and resetAt <= now then return nil end
    return math.max(0, total - done)
end

-- { { title =, short =, n =, lines = { ... } } } in the hover's order, and the total.
local function Ready()
    local groups, total = {}, 0
    if not CT.sv then return groups, total end
    local now = GetTimeStamp()
    local list = CT.Roster:List(nil, nil, CT.sv)
    local function Group(title, short, n, lines)
        groups[#groups + 1] = { title = title, short = short, n = n, lines = lines }
        total = total + n
    end

    -- research: free slots per character
    local n, lines = 0, {}
    for _, e in ipairs(list) do
        local idle = CT.Research.Idle(e.c, now)
        local free, crafts = 0, {}
        for _, slot in ipairs(idle) do
            free = free + slot.count
            crafts[#crafts + 1] = U.CraftName(slot.def.craft)
        end
        if free > 0 then
            n = n + 1   -- characters, not slots, so a few alts can't swamp the number
            lines[#lines + 1] = free == 1 and string.format(GetString(SI_FURYSCHARACTERTRACKER_NAME_1_SLOT_CRAFTS), e.name, table.concat(crafts, ", "))
                or string.format(GetString(SI_FURYSCHARACTERTRACKER_NAME_N_SLOTS_CRAFTS), e.name, free, table.concat(crafts, ", "))
        end
    end
    Group(GetString(SI_FURYSCHARACTERTRACKER_CHARACTERS_WITH_FREE_RESEARCH_SLOTS), GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_2), n, lines)

    -- riding lessons
    n, lines = 0, {}
    for _, e in ipairs(list) do
        if e.c.ridingReadyAt and e.c.ridingReadyAt <= now then
            n = n + 1
            lines[#lines + 1] = e.name
        end
    end
    Group(GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSONS_READY), GetString(SI_FURYSCHARACTERTRACKER_RIDING), n, lines)

    -- daily rewards on the character you are on
    n, lines = 0, {}
    local me = CT.sv.characters[GetCurrentCharacterId()]
    for _, def in ipairs(REWARDS) do
        local at = me and (me.rewardAt or {})[def.id]
        if at and at <= now then
            n = n + 1
            lines[#lines + 1] = def.what
        end
    end
    Group(GetString(SI_FURYSCHARACTERTRACKER_DAILY_REWARDS_WAITING_HERE), GetString(SI_FURYSCHARACTERTRACKER_DAILY_REWARDS), n, lines)

    -- unspent skill points
    n, lines = 0, {}
    for _, e in ipairs(list) do
        local points = e.c.unspent or 0
        if points > 0 then
            n = n + 1
            lines[#lines + 1] = string.format("%s: %d", e.name, points)
        end
    end
    Group(GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_TO_SPEND), GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_3), n, lines)

    -- weeklies
    n, lines = 0, {}
    local left = WeeklyEndeavorsLeft(now)
    if left and left > 0 then
        n = n + left
        lines[#lines + 1] = left == 1 and GetString(SI_FURYSCHARACTERTRACKER_N1_WEEKLY_ENDEAVOR_LEFT) or string.format(GetString(SI_FURYSCHARACTERTRACKER_N_WEEKLY_ENDEAVORS_LEFT), left)
    end
    for _, def in ipairs(BOARDS) do
        local board = Board(def.id, now)
        if board and board.score == 0 then
            n = n + 1
            lines[#lines + 1] = board.name ~= "" and string.format(GetString(SI_FURYSCHARACTERTRACKER_NO_SCORE_YET), def.what, board.name) or string.format(GetString(SI_FURYSCHARACTERTRACKER_NAME_NO_SCORE_YET), def.what)
        end
    end
    Group(GetString(SI_FURYSCHARACTERTRACKER_WEEKLIES_LEFT), GetString(SI_FURYSCHARACTERTRACKER_WEEKLIES), n, lines)
    return groups, total
end

CC:RegisterTile({
    id = "FurysCharacterTracker.ready",
    addon = ADDON,
    name = GetString(SI_FURYSCHARACTERTRACKER_READY_FOR_YOU),
    glyph = "EsoUI/Art/MainMenu/menuBar_skills_up.dds",
    order = 30,
    count = function() return select(2, Ready()), "warn" end,
    line = function()
        local groups, total = Ready()
        if total == 0 then return GetString(SI_FURYSCHARACTERTRACKER_NOTHING_READY_FOR_YOU) end
        local parts = {}
        for _, g in ipairs(groups) do
            if g.n > 0 then parts[#parts + 1] = string.format("%s %d", g.short, g.n) end
        end
        return string.format(GetString(SI_FURYSCHARACTERTRACKER_READY_LIST), table.concat(parts, ", "))
    end,
    tip = function()
        local groups, total = Ready()
        local lines = {}
        if total == 0 then lines[1] = GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_SLOTS_RIDING_LESSONS_DAILY_REWARDS) end
        for _, g in ipairs(groups) do
            if g.n > 0 then
                lines[#lines + 1] = string.format("%s: %d", g.title, g.n)
                for i, text in ipairs(g.lines) do
                    if i > 5 then lines[#lines + 1] = string.format(GetString(SI_FURYSCHARACTERTRACKER_AND_MORE), #g.lines - 5); break end
                    lines[#lines + 1] = "   " .. text
                end
            end
        end
        lines[#lines + 1] = GetString(SI_FURYSCHARACTERTRACKER_ON_THIS_ACCOUNT_CHARACTERS_COUNT_FROM)
        return table.concat(lines, "\n")
    end,
    open = function() CT.Window:Show("traits") end,
    menu = function()
        return {
            { GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_TAB), function() CT.Window:Show("traits") end },
            { GetString(SI_FURYSCHARACTERTRACKER_DAILY_TAB), function() CT.Window:Show("daily") end },
            { GetString(SI_FURYSCHARACTERTRACKER_WEEKLY_TAB), function() CT.Window:Show("weekly") end },
            { GetString(SI_FURYSCHARACTERTRACKER_COLLECTIONS_TAB_RIDING), function() CT.Window:Show("collections") end },
            { GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_TAB), function() CT.Window:Show("points") end },
        }
    end,
})

------------------------------------------------------------------------------
-- 1.9.16: "Coming up" on the Command Center's Bridge tab: for every character on the account
-- you are logged in on, the next research to finish in the next 7 days and the next riding
-- lesson. One line per character and kind, so a few alts can't fill the list. Asked only while
-- the Bridge is on screen, and worked out at most every 30 seconds. An older Command Center has
-- no "Coming up" list, so nothing is handed over.
------------------------------------------------------------------------------
if CC.RegisterTimeline then
    local WEEK = 7 * 86400
    local EVERY = 30
    local kept, keptAt = {}, 0

    local function OpenResearch() CT.Window:Show("traits") end
    local function OpenRiding() CT.Window:Show("collections") end

    CC:RegisterTimeline({
        id = "FurysCharacterTracker.timers",
        addon = ADDON,
        list = function()
            local now = GetTimeStamp()
            if now - keptAt < EVERY then return kept end
            local items = {}
            if CT.sv then
                for _, e in ipairs(CT.Roster:List(nil, nil, CT.sv)) do
                    local first, count = nil, 0
                    for _, entry in ipairs(e.c.researchCrafts or {}) do
                        for _, timer in ipairs(entry.timers or {}) do
                            if timer.endsAt > now and timer.endsAt - now <= WEEK then
                                count = count + 1
                                if not first or timer.endsAt < first.endsAt then first = timer end
                            end
                        end
                    end
                    if first then
                        local what = count > 1 and string.format(GetString(SI_FURYSCHARACTERTRACKER_ITEM_TRAIT_AND_N_MORE_THIS_WEEK), first.item, first.trait, count - 1)
                                    or (first.item .. ", " .. first.trait)
                        items[#items + 1] = { at = first.endsAt, text = string.format(GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_DONE_NAME), e.name), sub = what, open = OpenResearch }
                    end
                    local riding = e.c.ridingReadyAt
                    if riding and riding > now then
                        items[#items + 1] = { at = riding, text = string.format(GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSON_READY_NAME), e.name), open = OpenRiding }
                    end
                end
            end
            kept, keptAt = items, now
            return items
        end,
    })
end
