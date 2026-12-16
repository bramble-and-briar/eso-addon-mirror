-- Guild Dues: start-up, saved data, dates and shared helpers.

ESOC_GuildDues = ESOC_GuildDues or {}
local DU = ESOC_GuildDues

DU.NAME = "ESOCGuildDues"
DU.TITLE = "Guild Dues"

local DEFAULTS = {
    options = {
        remindAtLogin = true,
        askAtBank = true,
        weekHour = 14,
    },
    guilds = {},
}

function DU.Alert(text)
    pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, nil, DU.TITLE .. ": " .. text)
end

-- Calls a game function without letting an error stop the add-on.
function DU.Safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local result = { pcall(fn, ...) }
    if not result[1] then return nil end
    return unpack(result, 2)
end

function DU.Colour(hex, text)
    return "|c" .. hex .. text .. "|r"
end
DU.GREEN, DU.RED, DU.YELLOW, DU.GREY, DU.GOLD = "60d060", "ff7070", "ffd060", "a0a0a0", "f2cc66"

-- 20000 -> "20,000"
function DU.Gold(amount)
    local text = tostring(math.floor(amount or 0))
    local result = text
    repeat
        local count
        result, count = string.gsub(result, "^(-?%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return result
end

-- Reads "20k", "1.5m", "20,000" or "20000 gold". Returns nil if there is no number.
function DU.ParseGold(text)
    if not text then return nil end
    local lower = string.lower(tostring(text))
    local number, suffix, after = string.match(lower, "(%d[%d,%.]*)%s*([km]?)(%a?)")
    if not number then return nil end
    if after ~= "" then suffix = "" end -- "20,000 monthly" is not 20 million
    number = string.gsub(number, "[%.,]$", "")
    number = string.gsub(number, ",", "")
    local value = tonumber(number)
    if not value then return nil end
    if suffix == "k" then value = value * 1000 elseif suffix == "m" then value = value * 1000000 end
    return math.floor(value + 0.5)
end

function DU.Now()
    return GetTimeStamp()
end

-- Saved data is per server, because the same guild id means different guilds on NA and EU.
function DU.Key(guildId)
    return tostring(DU.Safe(GetWorldName) or "") .. ":" .. tostring(guildId)
end

function DU.Guild(guildId)
    local key = DU.Key(guildId)
    local guild = DU.sv.guilds[key]
    if not guild then
        guild = {
            mine = {},          -- my own payments: through, carry
            setup = {},         -- dues to use if the guild's text doesn't say: amount, period
            remind = true,
            officer = { on = false, paidRank = 0, unpaidRank = 0, billDays = 3, minDeposit = 0, auto = false,
                billsOn = true, autoBills = false, billWho = "everyone" },
            bills = {},         -- member (lower case) -> period number -> { sent, amount, subject, paid, returned }
            collected = 0,      -- bill payments received and not yet put in the guild bank
            exempt = {},        -- members never moved down
            marked = {},        -- members marked paid by hand (paid by mail), name -> period
            deposits = {},      -- guild bank gold deposits, event id -> { t, name, amount }
            log = {},
        }
        DU.sv.guilds[key] = guild
    end
    guild.bills = guild.bills or {}
    guild.collected = guild.collected or 0
    local officer = guild.officer
    officer.billWho = officer.billWho or "everyone"
    officer.billDays = officer.billDays or officer.graceDays or 3
    officer.graceDays = nil
    if officer.billsOn == nil then officer.billsOn = true end
    guild.name = DU.Safe(GetGuildName, guildId) or guild.name
    return guild
end

function DU.Log(guild, text)
    local stamp = DU.DayText(DU.Now())
    table.insert(guild.log, 1, (stamp ~= "" and (stamp .. "  ") or "") .. text)
    while #guild.log > 60 do table.remove(guild.log) end
end

function DU.MyGuilds()
    local list = {}
    for i = 1, (DU.Safe(GetNumGuilds) or 0) do
        local id = DU.Safe(GetGuildId, i)
        if id and id ~= 0 then list[#list + 1] = id end
    end
    return list
end

-- Days since 1970-01-01 <-> calendar date (Howard Hinnant's algorithm; no os.date needed).
function DU.DateFromDays(days)
    local z = days + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local y = yoe + era * 400
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    if m <= 2 then y = y + 1 end
    return y, m, d
end

function DU.DaysFromDate(y, m, d)
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = m > 2 and m - 3 or m + 9
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local WEEKDAYS = { "Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed" }

-- "Tue 16 Dec", in UTC like the trader week.
function DU.DayText(t)
    local days = math.floor(t / 86400)
    local _, m, d = DU.DateFromDays(days)
    return WEEKDAYS[days % 7 + 1] .. " " .. d .. " " .. MONTHS[m]
end

local function onLoaded(_, addonName)
    if addonName ~= DU.NAME then return end
    EVENT_MANAGER:UnregisterForEvent(DU.NAME, EVENT_ADD_ON_LOADED)
    DU.sv = ZO_SavedVars:NewAccountWide("ESOCGuildDues_SV", 1, nil, DEFAULTS)
    DU.Pay.Install()
    DU.Ranks.Install()
    DU.Settings.Install()
    local first = true
    EVENT_MANAGER:RegisterForEvent(DU.NAME, EVENT_PLAYER_ACTIVATED, function()
        if not first then return end
        first = false
        zo_callLater(DU.Pay.RemindAll, 6000)
        zo_callLater(DU.Ranks.AutoAll, 15000)
    end)
end

EVENT_MANAGER:RegisterForEvent(DU.NAME, EVENT_ADD_ON_LOADED, onLoaded)
