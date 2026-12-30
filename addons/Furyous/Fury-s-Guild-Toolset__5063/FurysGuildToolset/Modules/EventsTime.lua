-- Events, time: reads the start time of a sign-up sheet, in any time zone, and shows it in yours.

local GT = FurysGuildToolset
local Events = GT.Events
local Printable = Events.Printable

-- The event's start time as a timestamp.
local MONTHS = { jan = 1, feb = 2, mar = 3, apr = 4, may = 5, jun = 6, jul = 7, aug = 8, sep = 9, oct = 10, nov = 11, dec = 12 }
local MONTH_FULL = {
    january = 1, february = 2, march = 3, april = 4, june = 6, july = 7, august = 8,
    september = 9, sept = 9, october = 10, november = 11, december = 12,
}
local WEEKDAYS = {
    sun = 0, sunday = 0, mon = 1, monday = 1, tue = 2, tues = 2, tuesday = 2, wed = 3, weds = 3, wednesday = 3,
    thu = 4, thur = 4, thurs = 4, thursday = 4, fri = 5, friday = 5, sat = 6, saturday = 6,
}
-- Time zones by the names people write. rule "us" / "eu": summer time by that region's dates,
-- so "CT", "CST" and "CDT" all mean the clock in Chicago on that date.
local ZONES = {
    et = { -5, "us" }, est = { -5, "us" }, edt = { -5, "us" }, eastern = { -5, "us" },
    ct = { -6, "us" }, cst = { -6, "us" }, cdt = { -6, "us" }, central = { -6, "us" },
    mt = { -7, "us" }, mst = { -7, "us" }, mdt = { -7, "us" }, mountain = { -7, "us" },
    pt = { -8, "us" }, pst = { -8, "us" }, pdt = { -8, "us" }, pacific = { -8, "us" },
    akst = { -9, "us" }, akdt = { -9, "us" }, hst = { -10 },
    utc = { 0 }, gmt = { 0 }, uk = { 0, "eu" }, bst = { 1 }, wet = { 0, "eu" }, west = { 0, "eu" },
    cet = { 1, "eu" }, cest = { 1, "eu" }, eet = { 2, "eu" }, eest = { 2, "eu" }, msk = { 3 },
    awst = { 8 }, jst = { 9 }, aest = { 10 }, aedt = { 11 }, nzst = { 12 }, nzdt = { 13 },
}
Events.ZONES = ZONES

local function MonthOf(word)
    if not word then return nil end
    if MONTH_FULL[word] then return MONTH_FULL[word] end
    if #word == 3 then return MONTHS[word] end
    return nil
end

-- Days since 1970-01-01 for a calendar date, and back (no time zone involved).
local function DaysFromCivil(y, m, d)
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local function CivilFromDays(z)
    z = z + 719468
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

local function Weekday(days) return (days + 4) % 7 end   -- 0 = Sunday

-- Summer time (+1 hour) for a wall-clock time in a zone with a rule.
local function SummerHour(zone, y, wall)
    if zone[2] == "us" then
        -- Second Sunday in March, 2 AM, to the first Sunday in November, 2 AM (local clock).
        local march = DaysFromCivil(y, 3, 1)
        local startDay = march + (7 - Weekday(march)) % 7 + 7
        local nov = DaysFromCivil(y, 11, 1)
        local endDay = nov + (7 - Weekday(nov)) % 7
        if wall >= startDay * 86400 + 7200 and wall < endDay * 86400 + 7200 then return 1 end
    elseif zone[2] == "eu" then
        -- Last Sunday in March to the last Sunday in October, 1 AM UTC.
        local utc = wall - zone[1] * 3600
        local marchEnd = DaysFromCivil(y, 4, 1) - 1
        local octEnd = DaysFromCivil(y, 11, 1) - 1
        local startDay, endDay = marchEnd - Weekday(marchEnd), octEnd - Weekday(octEnd)
        if utc >= startDay * 86400 + 3600 and utc < endDay * 86400 + 3600 then return 1 end
    end
    return 0
end

-- A wall-clock time in a zone (nil = your own) as a timestamp.
local function Stamp(zone, y, mo, d, h, mi)
    if zone then
        local wall = DaysFromCivil(y, mo, d) * 86400 + h * 3600 + mi * 60
        return wall - (zone[1] + SummerHour(zone, y, wall)) * 3600
    end
    return os.time({ year = y, month = mo, day = d, hour = h, min = mi, sec = 0 })
end

-- Today's date in a zone (nil = your own): days since 1970.
local function TodayIn(zone, now)
    if zone then
        local guess = now + zone[1] * 3600
        local y = CivilFromDays(math.floor(guess / 86400))
        guess = guess + SummerHour(zone, y, guess) * 3600
        return math.floor(guess / 86400)
    end
    local y, m, d = os.date("%Y-%m-%d", now):match("(%d+)%-(%d+)%-(%d+)")
    return DaysFromCivil(tonumber(y), tonumber(m), tonumber(d))
end

local function ZoneIn(lower)
    local sign, hours = lower:match("[^%a]utc%s*([%+%-])%s*(%d%d?)")
    if not sign then sign, hours = lower:match("[^%a]gmt%s*([%+%-])%s*(%d%d?)") end
    if sign then
        hours = tonumber(hours)
        return { sign == "-" and -hours or hours }, "UTC" .. sign .. hours
    end
    for word in lower:gmatch("%a+") do
        if ZONES[word] then return ZONES[word], zo_strupper(word) end
    end
    return nil
end

-- 2026-12-23: a sheet filled from the Calendar tab carries the Discord time code "<t:1798311630:F>";
-- on screen it reads as your own date and time. Discord copies keep the code.
local function OwnTime(text, Words)
    if not text then return nil end
    return (tostring(text):gsub("<t:(%d+)[^>]*>", function(ts) return Words(tonumber(ts)) end))
end

local function TwelveHours(ts) return (GT.Theme.OsDate("%a %b %d, %I:%M %p", ts):gsub(" 0", " ")) end

-- "Tue Dec 29, 8:00 PM", or 20:00 with the 24-hour clock picked for all Fury addons.
function Events.DateTime(ts)
    return GT.Theme.OsDate("%a %b %d, ", ts):gsub(" 0", " ") .. GT.Theme.Time(ts)
end

function Events.ShowTime(text) return OwnTime(text, Events.DateTime) end

-- The same for text other people read (guild chat, whispers). The clock is yours, so the guild's time
-- zone word saved with a Calendar event (" Central") goes behind it. Always with AM or PM, as before.
function Events.ChatTime(ev)
    local text = OwnTime(ev.time, TwelveHours)
    if text and ev.zone and tostring(ev.time):find("<t:%d+") then text = text .. ev.zone end
    return text
end

-- Returns the timestamp and the time zone name it used ("CT", or nil for your own).
-- "nov 14, 2026" as month, day, year (year nil when not written). Not the hour of "26 nov 14:00".
local function MonthThenDay(lower)
    for name, dd, colon, rest in lower:gmatch("(%a+)%.?%s+(%d+)(:?)%a*,?%s*(%d*)") do
        if MonthOf(name) and #dd <= 2 and colon == "" then
            return MonthOf(name), tonumber(dd), #rest == 4 and tonumber(rest) or nil
        end
    end
end

-- "14 nov 2026" as month, day, year (year nil when not written).
local function DayThenMonth(lower)
    for dd, name, rest in lower:gmatch("(%d+)%a*%.?%s+(%a+)%.?,?%s*(%d*)") do
        if MonthOf(name) and #dd <= 2 then
            return MonthOf(name), tonumber(dd), #rest == 4 and tonumber(rest) or nil
        end
    end
end

-- Time of day: "20:00", "8:00 PM", "8pm", "8 p.m.". Returns the hour (0-23) and the minute, or nil.
local function TimeOfDay(lower)
    local h, m = lower:match("(%d%d?):(%d%d)")
    local half
    if h then
        half = lower:match("%d:%d%d%s*([ap])%.?m[^%a]")
    else
        h, half = lower:match("[^%d:](%d%d?)%s*([ap])%.?m[^%a]")
        m = "0"
    end
    if not h then return nil end
    local hour, minute = tonumber(h), tonumber(m)
    if half == "p" and hour < 12 then
        hour = hour + 12
    elseif half == "a" and hour == 12 then
        hour = 0
    end
    if hour > 23 or minute > 59 then return nil end
    return hour, minute
end

-- The date: "2026-11-28", "November 28, 2026", "Nov 28", "28 November 2026", "11/28/2026". Returns the
-- year (nil when not written), month and day; month is nil when there is no date.
local function DateIn(lower)
    local year, month, day
    -- "2026.11.26" and "2026/11/26" too (the game read a dotted date as today).
    local y, mo, d = lower:match("(%d%d%d%d)[%-%./](%d%d?)[%-%./](%d%d?)")
    if y then
        year, month, day = tonumber(y), tonumber(mo), tonumber(d)
    end
    -- "26.11.2026" (day first, as in Europe).
    if not month then
        local d2, m2, y2 = lower:match("[^%d](%d%d?)%.(%d%d?)%.(%d%d%d%d)")
        if d2 then year, month, day = tonumber(y2), tonumber(m2), tonumber(d2) end
    end
    if not month then
        local y3
        month, day, y3 = MonthThenDay(lower)
        year = y3 or year
    end
    if not month then
        local y3
        month, day, y3 = DayThenMonth(lower)
        year = y3 or year
    end
    if not month then
        local m2, d2, y2 = lower:match("[^%d](%d%d?)/(%d%d?)/?(%d*)")
        if m2 then
            month, day = tonumber(m2), tonumber(d2)
            -- "26/11/2026": day first.
            if month > 12 and day <= 12 then month, day = day, month end
            if #y2 == 4 then
                year = tonumber(y2)
            elseif #y2 == 2 then
                year = 2000 + tonumber(y2)
            end
        end
    end
    return year, month, day
end

function Events.StartTime(text, now)
    if not text or text == "" then return nil end
    now = now or GetTimeStamp()
    local code = tostring(text):match("<t:(%d+)")
    if code then return tonumber(code), "Discord" end
    local lower = " " .. zo_strlower(Printable(text)):gsub("[\128-\255]+", " ") .. " "

    local hour, minute = TimeOfDay(lower)
    if not hour then return nil end
    local zone, zoneName = ZoneIn(lower)
    local year, month, day = DateIn(lower)
    if month then
        if month < 1 or month > 12 or day < 1 or day > 31 then return nil end
        if year then return Stamp(zone, year, month, day, hour, minute), zoneName end
        -- No year: this year, unless that's long past (next year) or far ahead (last year).
        local thisYear = CivilFromDays(TodayIn(zone, now))
        local ts = Stamp(zone, thisYear, month, day, hour, minute)
        if ts < now - 60 * 86400 then
            ts = Stamp(zone, thisYear + 1, month, day, hour, minute)
        elseif ts > now + 300 * 86400 then
            ts = Stamp(zone, thisYear - 1, month, day, hour, minute)
        end
        return ts, zoneName
    end

    -- A date written some other way is an error, not today.
    if lower:find("%d[%-%./]%d") then return nil end

    -- No date: a day name ("Saturday 8pm" = the next Saturday), "tomorrow", or today.
    local today = TodayIn(zone, now)
    local target, step = today, 1
    for word in lower:gmatch("%a+") do
        if WEEKDAYS[word] then target = today + (WEEKDAYS[word] - Weekday(today)) % 7; step = 7; break end
        if word == "tomorrow" then target = today + 1; step = 0; break end
        if word == "today" or word == "tonight" then step = 0; break end
    end
    local ty, tm, td = CivilFromDays(target)
    local ts = Stamp(zone, ty, tm, td, hour, minute)
    -- Already over by more than a few hours: the next one (next week for a day name).
    if ts < now - 6 * 3600 and step > 0 then
        ty, tm, td = CivilFromDays(target + step)
        ts = Stamp(zone, ty, tm, td, hour, minute)
    end
    return ts, zoneName
end

-- The short name of your own time zone for the template's example time: "CT", "CET", "UTC+3".
function Events.YourZoneName(now)
    now = now or GetTimeStamp()
    local today = TodayIn(nil, now)
    local h, mi = os.date("%H:%M", now):match("(%d+):(%d+)")
    local wall = today * 86400 + tonumber(h) * 3600 + tonumber(mi) * 60
    local offset = math.floor((wall - now) / 60 + 0.5) / 60
    local y = CivilFromDays(today)
    for _, name in ipairs({ "et", "ct", "mt", "pt", "uk", "cet", "eet" }) do
        local zone = ZONES[name]
        if zone[1] + SummerHour(zone, y, wall) == offset then return zo_strupper(name) end
    end
    if offset == 0 then return "UTC" end
    if offset == math.floor(offset) then
        return string.format("UTC%s%d", offset > 0 and "+" or "-", math.abs(offset))
    end
    return "UTC"
end
