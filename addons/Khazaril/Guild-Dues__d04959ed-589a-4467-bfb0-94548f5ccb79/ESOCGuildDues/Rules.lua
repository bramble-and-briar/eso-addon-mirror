-- Guild Dues: how much each guild charges, how often, and the dates of each period.
-- A guild tells every member's add-on its dues with one line in About Us or the Message of the Day,
-- such as "Dues: 20k weekly". A member can also type them in if the guild hasn't added the line.

local DU = ESOC_GuildDues
local Rules = {}
DU.Rules = Rules

Rules.PERIODS = { "week", "month", "year" }
Rules.PERIOD_WORD = { week = "a week", month = "a month", year = "a year" }
Rules.PERIOD_LINE = { week = "weekly", month = "monthly", year = "yearly" }

-- Days after the trader change (Tuesday) for each weekday a guild might name as its due day
Rules.WEEKDAYS = { { "tue", "Tuesday" }, { "wed", "Wednesday" }, { "thu", "Thursday" }, { "fri", "Friday" },
    { "sat", "Saturday" }, { "sun", "Sunday" }, { "mon", "Monday" } }
Rules.DEFAULT_DUE = { week = 3, month = 7, year = 30 }

-- Lengths a guild can offer besides one period, e.g. "75,000 for 4 weeks"
Rules.OPTION_LENGTHS = { week = { 2, 4, 13, 26, 52 }, month = { 2, 3, 6, 12 }, year = { 2, 3 } }

-- "4 weeks", "1 month"
function Rules.Length(period, count)
    return count .. " " .. period .. (count == 1 and "" or "s")
end

-- The extra options in a line: "75k for 4 weeks", "800,000 for 52 weeks".
local function parseOptions(lower, period)
    local list = {}
    for number, count, unit in string.gmatch(lower, "(%d[%d,%.]*%s*[km]?)%s+for%s+(%d+)%s+(%a+)") do
        local amount = DU.ParseGold(number)
        count = tonumber(count)
        if amount and amount >= 100 and count and count > 1 and string.sub(unit, 1, #period) == period then
            list[#list + 1] = { periods = count, amount = amount }
        end
    end
    return list
end

local PERIOD_PATTERNS = {
    { "week", "week" }, { "month", "month" }, { "year", "year" }, { "annual", "year" },
}

-- Finds the dues line in a guild's text. Returns amount, period, due days (or nil), extra options; or nil.
function Rules.Parse(text)
    if not text or text == "" then return nil end
    for line in string.gmatch(tostring(text) .. "\n", "(.-)\n") do
        local lower = string.lower(line)
        local at = string.find(lower, "dues", 1, true)
        if at then
            local period
            for _, pattern in ipairs(PERIOD_PATTERNS) do
                if string.find(lower, pattern[1], 1, true) then period = pattern[2]; break end
            end
            -- The first number of at least 100 on the line is the amount ("20k", "20,000")
            local amount
            local pos = 1
            while true do
                local first, last = string.find(lower, "%d[%d,%.]*", pos)
                if not first then break end
                local value = DU.ParseGold(string.sub(lower, first))
                if value and value >= 100 then amount = value; break end
                pos = last + 1
            end
            if amount and period then
                local due
                -- "due Friday", "due by Fri", "due on friday"
                local word
                local rest = string.match(lower, "due%s+(.*)")
                for w in string.gmatch(rest or "", "%a+") do
                    if w ~= "by" and w ~= "on" and w ~= "every" then word = string.sub(w, 1, 3) break end
                end
                if word and period == "week" then
                    for i, day in ipairs(Rules.WEEKDAYS) do
                        if day[1] == word then due = i - 1 end
                    end
                end
                return amount, period, due, parseOptions(lower, period)
            end
        end
    end
    return nil
end

-- The line officers put in About Us. options: the full list from Rules.For (the first is one period).
function Rules.Line(amount, period, dueDays, options)
    local due = ""
    if period == "week" and dueDays and Rules.WEEKDAYS[dueDays + 1] then due = ", due " .. Rules.WEEKDAYS[dueDays + 1][2] end
    local extra = {}
    for _, option in ipairs(options or {}) do
        if option.periods > 1 then extra[#extra + 1] = DU.Gold(option.amount) .. " for " .. Rules.Length(period, option.periods) end
    end
    local more = #extra > 0 and (" (or " .. table.concat(extra, ", ") .. ")") or ""
    return "Dues: " .. DU.Gold(amount) .. " gold " .. (Rules.PERIOD_LINE[period] or "weekly") .. more .. due .. ", paid into the guild bank"
end

-- The dues in force for a guild: amount, period, source ("guild" or "mine"), due days; or nil if none.
-- Due days count from the start of the period; the officer's own setting wins for the officer.
-- Fifth value: the ways to pay, { { periods = 1, amount = dues }, { periods = 4, amount = 75000 }, ... }.
function Rules.For(guildId)
    local guild = DU.Guild(guildId)
    local amount, period, due, extra = Rules.Parse(DU.Safe(GetGuildDescription, guildId))
    if not amount then amount, period, due, extra = Rules.Parse(DU.Safe(GetGuildMotD, guildId)) end
    local source = "guild"
    local setup = guild.setup
    if not amount then
        if not setup.amount or setup.amount <= 0 then return nil end
        amount, period, source = setup.amount, setup.period or "week", "mine"
        extra = nil
    end
    -- The officer's own options win for the officer, and fill in when the guild text names none
    if (guild.officer.on or not extra or #extra == 0) and setup.extra then
        local mine = {}
        for _, option in ipairs(setup.extra) do
            if (option.periods or 0) > 1 and (option.amount or 0) > 0 then mine[#mine + 1] = option end
        end
        if guild.officer.on or #mine > 0 then extra = mine end
    end
    if guild.officer.on and guild.officer.dueDays then due = guild.officer.dueDays end
    local options = { { periods = 1, amount = amount } }
    for _, option in ipairs(extra or {}) do options[#options + 1] = { periods = option.periods, amount = option.amount } end
    table.sort(options, function(a, b) return a.periods < b.periods end)
    return amount, period, source, due or Rules.DEFAULT_DUE[period] or 3, options
end

-- When the dues for a period are due.
function Rules.DueTime(period, number, dueDays)
    return Rules.Start(period, number) + (dueDays or Rules.DEFAULT_DUE[period] or 3) * 86400
end

-- Trader week: starts Tuesday at the trader change (UTC hour in options, 14 by default).
-- 1970-01-06 was a Tuesday.
local function weekStart0()
    return 5 * 86400 + (DU.sv and DU.sv.options.weekHour or 14) * 3600
end

-- Period number for a time: whole weeks, months or years since 1970.
function Rules.Period(period, t)
    if period == "month" or period == "year" then
        local y, m = DU.DateFromDays(math.floor(t / 86400))
        if period == "year" then return y - 1970 end
        return (y - 1970) * 12 + (m - 1)
    end
    return math.floor((t - weekStart0()) / 604800)
end

-- When a period starts (UTC seconds).
function Rules.Start(period, number)
    if period == "year" then return DU.DaysFromDate(1970 + number, 1, 1) * 86400 end
    if period == "month" then
        local y = 1970 + math.floor(number / 12)
        return DU.DaysFromDate(y, number % 12 + 1, 1) * 86400
    end
    return weekStart0() + number * 604800
end

function Rules.Current(period)
    return Rules.Period(period, DU.Now())
end

-- "Tue 16 Dec" style date of the end of a period (the start of the next one).
function Rules.EndText(period, number)
    return DU.DayText(Rules.Start(period, number + 1))
end

function Rules.Describe(amount, period)
    return DU.Gold(amount) .. " " .. (Rules.PERIOD_WORD[period] or "")
end
