-- Guild Manager: start-up, the guild lock, saved data, dates and shared helpers.
-- Only officers in approved guilds use it. Members never need it: they buy raffle tickets by
-- depositing gold in the guild bank and read news in the Message of the Day and guild chat.

ESOC_GuildManager = ESOC_GuildManager or {}
local GM = ESOC_GuildManager

GM.NAME = "ESOCGuildManager"
GM.TITLE = "Guild Manager"

-- The guilds Guild Manager works in. Everywhere else it does nothing.
-- euServer: false means the guild is on a North American server.
GM.APPROVED = {
    { name = "Return to Wayshrine", euServer = false },
}

local DEFAULTS = {
    guilds = {},
}

function GM.Alert(text)
    pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, nil, GM.TITLE .. ": " .. text)
end

-- Calls a game function without letting an error stop the add-on.
function GM.Safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local result = { pcall(fn, ...) }
    if not result[1] then return nil end
    return unpack(result, 2)
end

function GM.Colour(hex, text)
    return "|c" .. hex .. text .. "|r"
end
GM.GREEN, GM.RED, GM.YELLOW, GM.GREY, GM.GOLD = "60d060", "ff7070", "ffd060", "a0a0a0", "f2cc66"

-- 20000 -> "20,000"
function GM.Gold(amount)
    local text = tostring(math.floor(amount or 0))
    local result = text
    repeat
        local count
        result, count = string.gsub(result, "^(-?%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return result
end

-- Reads "20k", "1.5m", "20,000" or "20000 gold". Returns nil if there is no number.
function GM.ParseGold(text)
    if not text then return nil end
    local lower = string.lower(tostring(text))
    local number, suffix, after = string.match(lower, "(%d[%d,%.]*)%s*([km]?)(%a?)")
    if not number then return nil end
    if after ~= "" then suffix = "" end
    number = string.gsub(number, "[%.,]$", "")
    number = string.gsub(number, ",", "")
    local value = tonumber(number)
    if not value then return nil end
    if suffix == "k" then value = value * 1000 elseif suffix == "m" then value = value * 1000000 end
    return math.floor(value + 0.5)
end

function GM.Now()
    return GetTimeStamp()
end

function GM.Plural(count, word)
    return count .. " " .. word .. (count == 1 and "" or "s")
end

-- Whether this game server is a European one (Xbox EU's server name ends in "eu").
function GM.IsEU()
    local world = string.lower(tostring(GM.Safe(GetWorldName) or ""))
    return string.find(world, "eu", 1, true) ~= nil
end

-- Whether a guild is one Guild Manager is allowed to work in.
function GM.Approved(guildId)
    local name = string.lower(tostring(GM.Safe(GetGuildName, guildId) or ""))
    if name == "" then return false end
    local eu = GM.IsEU()
    for _, entry in ipairs(GM.APPROVED) do
        if string.lower(entry.name) == name and entry.euServer == eu then return true end
    end
    return false
end

-- What my rank in this guild is allowed to do.
function GM.Can(guildId, permission)
    return GM.Safe(DoesPlayerHaveGuildPermission, guildId, permission) == true
end

-- Officers: ranks the game lets remove members, edit the Message of the Day or see bank gold.
function GM.IsOfficer(guildId)
    return GM.Can(guildId, GUILD_PERMISSION_REMOVE) or GM.Can(guildId, GUILD_PERMISSION_SET_MOTD)
        or GM.Can(guildId, GUILD_PERMISSION_BANK_VIEW_DEPOSIT_HISTORY)
end

-- Approved guilds where I'm an officer: the only guilds Guild Manager shows.
function GM.MyGuilds()
    local list = {}
    for i = 1, (GM.Safe(GetNumGuilds) or 0) do
        local id = GM.Safe(GetGuildId, i)
        if id and id ~= 0 and GM.Approved(id) and GM.IsOfficer(id) then list[#list + 1] = id end
    end
    return list
end

-- The guild chat channel for a guild (guild 1 to 5 in the player's own order).
function GM.ChatChannel(guildId)
    for i = 1, (GM.Safe(GetNumGuilds) or 0) do
        if GM.Safe(GetGuildId, i) == guildId then return CHAT_CHANNEL_GUILD_1 + i - 1 end
    end
    return nil
end

-- Saved data is per server, because the same guild id means different guilds on NA and EU.
function GM.Key(guildId)
    return tostring(GM.Safe(GetWorldName) or "") .. ":" .. tostring(guildId)
end

function GM.Guild(guildId)
    local key = GM.Key(guildId)
    local guild = GM.sv.guilds[key]
    if not guild then
        guild = {
            deposits = {},   -- guild bank gold deposits, event id -> { t, name, amount }
            raffle = nil,    -- the current raffle, see Raffle.lua
            raffleSetup = { price = 1000, days = 7, maxTickets = 100, onePrizeEach = true, prizes = { "50%" } },
            past = {},       -- finished raffles, newest first (last 10)
            inactive = { days = 30, warn = true, warnDays = 7, protectRank = 0 },
            away = {},       -- member (lower case) -> away until (time)
            warned = {},     -- member (lower case) -> time warned
            keep = {},       -- member (lower case) -> true: never listed as inactive
            announcement = "",
            log = {},
        }
        GM.sv.guilds[key] = guild
    end
    guild.name = GM.Safe(GetGuildName, guildId) or guild.name
    return guild
end

function GM.Log(guild, text)
    local stamp = GM.DayText(GM.Now())
    table.insert(guild.log, 1, stamp .. "  " .. text)
    while #guild.log > 80 do table.remove(guild.log) end
end

-- Days since 1970-01-01 -> calendar date (Howard Hinnant's algorithm; no os.date needed).
function GM.DateFromDays(days)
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

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local WEEKDAYS = { "Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed" }

-- "Sat 20 Dec", in UTC like the trader week.
function GM.DayText(t)
    local days = math.floor(t / 86400)
    local _, m, d = GM.DateFromDays(days)
    return WEEKDAYS[days % 7 + 1] .. " " .. d .. " " .. MONTHS[m]
end

-- "Sat 20 Dec 20:00 UTC"
function GM.TimeText(t)
    local seconds = t % 86400
    return GM.DayText(t) .. string.format(" %02d:%02d UTC", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
end

local function onLoaded(_, addonName)
    if addonName ~= GM.NAME then return end
    EVENT_MANAGER:UnregisterForEvent(GM.NAME, EVENT_ADD_ON_LOADED)
    GM.sv = ZO_SavedVars:NewAccountWide("ESOCGuildManager_SV", 1, nil, DEFAULTS)
    GM.Settings.Install()
end

EVENT_MANAGER:RegisterForEvent(GM.NAME, EVENT_ADD_ON_LOADED, onLoaded)
