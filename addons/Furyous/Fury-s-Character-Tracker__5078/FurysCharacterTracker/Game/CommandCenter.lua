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

local function Plural(n, one, many) return n == 1 and one or many end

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
                open[#open + 1] = def.short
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
    name = "Writs open today",
    glyph = "EsoUI/Art/Inventory/inventory_tabIcon_crafting_up.dds",
    essential = true,
    order = 10,
    count = function() return select(2, OpenWrits()), "warn" end,
    line = function()
        local list, total = OpenWrits()
        if total == 0 then return "All writs done today" end
        return string.format("%d %s open on %d %s", total, Plural(total, "writ", "writs"), #list, Plural(#list, "character", "characters"))
    end,
    tip = function()
        local list = OpenWrits()
        if #list == 0 then return "Daily crafting writs not done yet today, for the crafts each character did in the last two weeks. None right now." end
        local lines = { "Writs not done yet today:" }
        for _, row in ipairs(list) do lines[#lines + 1] = row.name .. ": " .. table.concat(row.crafts, ", ") end
        lines[#lines + 1] = "Click to open the Daily tab."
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
    name = "Daily endeavors left",
    glyph = "EsoUI/Art/MainMenu/menuBar_journal_up.dds",
    essential = true,
    order = 20,
    count = function()
        local done, total = Endeavors()
        if not done then return 0 end
        return total - done, "warn"
    end,
    line = function()
        local done, total = Endeavors()
        if not done then return "Daily endeavors not read yet today" end
        if done >= total then return string.format("All %d daily endeavors done", total) end
        return string.format("%d of %d daily endeavors left", total - done, total)
    end,
    tip = "The account's daily endeavors (Challenges) not finished yet today. Click to open the Daily tab.",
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
local REWARDS = { { id = "dungeon", what = "random dungeon" }, { id = "battleground", what = "battleground" },
                  { id = "tribute", what = "Tales of Tribute" } }
local BOARDS = { { id = "trial", what = "Weekly trial" }, { id = "arena", what = "Weekly arena" } }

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
            lines[#lines + 1] = string.format("%s: %d %s (%s)", e.name, free, Plural(free, "slot", "slots"), table.concat(crafts, ", "))
        end
    end
    Group("Characters with free research slots", "research", n, lines)

    -- riding lessons
    n, lines = 0, {}
    for _, e in ipairs(list) do
        if e.c.ridingReadyAt and e.c.ridingReadyAt <= now then
            n = n + 1
            lines[#lines + 1] = e.name
        end
    end
    Group("Riding lessons ready", "riding", n, lines)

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
    Group("Daily rewards waiting here", "daily rewards", n, lines)

    -- unspent skill points
    n, lines = 0, {}
    for _, e in ipairs(list) do
        local points = e.c.unspent or 0
        if points > 0 then
            n = n + 1
            lines[#lines + 1] = string.format("%s: %d", e.name, points)
        end
    end
    Group("Skill points to spend", "skill points", n, lines)

    -- weeklies
    n, lines = 0, {}
    local left = WeeklyEndeavorsLeft(now)
    if left and left > 0 then
        n = n + left
        lines[#lines + 1] = string.format("%d weekly %s left", left, Plural(left, "endeavor", "endeavors"))
    end
    for _, def in ipairs(BOARDS) do
        local board = Board(def.id, now)
        if board and board.score == 0 then
            n = n + 1
            lines[#lines + 1] = board.name ~= "" and string.format("%s: %s, no score yet", def.what, board.name) or (def.what .. ": no score yet")
        end
    end
    Group("Weeklies left", "weeklies", n, lines)
    return groups, total
end

CC:RegisterTile({
    id = "FurysCharacterTracker.ready",
    addon = ADDON,
    name = "Ready for you",
    glyph = "EsoUI/Art/MainMenu/menuBar_skills_up.dds",
    order = 30,
    count = function() return select(2, Ready()), "warn" end,
    line = function()
        local groups, total = Ready()
        if total == 0 then return "Nothing ready for you" end
        local parts = {}
        for _, g in ipairs(groups) do
            if g.n > 0 then parts[#parts + 1] = string.format("%s %d", g.short, g.n) end
        end
        return "Ready: " .. table.concat(parts, ", ")
    end,
    tip = function()
        local groups, total = Ready()
        local lines = {}
        if total == 0 then lines[1] = "Research slots, riding lessons, daily rewards, skill points and weeklies. Nothing waiting on this account right now." end
        for _, g in ipairs(groups) do
            if g.n > 0 then
                lines[#lines + 1] = string.format("%s: %d", g.title, g.n)
                for i, text in ipairs(g.lines) do
                    if i > 5 then lines[#lines + 1] = string.format("   ...and %d more", #g.lines - 5); break end
                    lines[#lines + 1] = "   " .. text
                end
            end
        end
        lines[#lines + 1] = "On this account. Characters count from their last login. Click to open the Research tab, Shift+click for the others."
        return table.concat(lines, "\n")
    end,
    open = function() CT.Window:Show("traits") end,
    menu = function()
        return {
            { "Research tab", function() CT.Window:Show("traits") end },
            { "Daily tab", function() CT.Window:Show("daily") end },
            { "Weekly tab", function() CT.Window:Show("weekly") end },
            { "Collections tab (riding)", function() CT.Window:Show("collections") end },
            { "Skill points tab", function() CT.Window:Show("points") end },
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
                        local what = first.item .. ", " .. first.trait
                        if count > 1 then what = what .. string.format(" (and %d more this week)", count - 1) end
                        items[#items + 1] = { at = first.endsAt, text = "Research done: " .. e.name, sub = what, open = OpenResearch }
                    end
                    local riding = e.c.ridingReadyAt
                    if riding and riding > now then
                        items[#items + 1] = { at = riding, text = "Riding lesson ready: " .. e.name, open = OpenRiding }
                    end
                end
            end
            kept, keptAt = items, now
            return items
        end,
    })
end
