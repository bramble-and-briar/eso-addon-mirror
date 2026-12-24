-- Events: sign-ups from a sesh (Discord bot) event post, checked against who is in your group.
--
-- You copy the sesh post in Discord and paste it into the Events tab (Ctrl+V). The tab reads
-- the title, time, CP requirement and every sign-up section with its count and limit, such as
-- "Tank (1 / 2)", "DPS (1 / 8)", "Waitlisted (3)" (that role's waitlist), "Standby (0)" or "Attendees (4)" for a class with no limit.
-- Each sign-up is matched to an @account (by name, or the account you pick once) and shown as
-- in group, online, or offline.
--
-- Written from the ESO API and the ZOS UI source. What the game lets an addon do here:
--   Chat: an addon can't send chat. Whispers and guild ads go into the chat box with
--   StartChatInput and you press Enter.
--   Group invites: GroupInviteByName runs only when you click Invite.
--   Mail: opens filled in for you to send (GT.Actions.Warn).
--   Group Finder: the listing is filled in the same way the game's own Create window does it
--   (SetGroupFinderUserTypeGroupListing* on the draft, then RequestCreateGroupListing), only
--   after you check the text and press Create listing. Applicants are accepted in the game's
--   Group Finder window, by you.
--   Discord: the addon can't reach Discord. "Copy for Discord" shows the text to copy.
-- Off on a new install.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions

local Events = GT:RegisterModule("events", {})
GT.Events = Events

local MAX_PASTE = 12000
local MAX_CHAT = 350
local REFRESH_DELAY_MS = 500
local CHAT_EVENT_NAME = "FurysGuildToolset_EventsChat"
local DRAFT = GROUP_FINDER_GROUP_LISTING_USER_TYPE_GROUP_LISTING_DRAFT

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}

local ROLE_OF_KIND = { tank = LFG_ROLE_TANK, heal = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }
local ROLE_NAME = { [LFG_ROLE_TANK] = GetString(SI_LFGROLE2), [LFG_ROLE_HEAL] = GetString(SI_LFGROLE4), [LFG_ROLE_DPS] = "DPS" }
local NEED_WORDS = { tank = { GetString(SI_FURYSGUILDTOOLSET_TANK_2), GetString(SI_FURYSGUILDTOOLSET_TANKS) }, heal = { GetString(SI_FURYSGUILDTOOLSET_HEALER_2), GetString(SI_FURYSGUILDTOOLSET_HEALERS) }, dps = { "DPS", "DPS" } }

-- Short names people use for trials, so "vSS" in a post finds Sunspire in the Group Finder.
local TRIAL_ALIASES = {
    hrc = "helracitadel", aa = "aetherianarchive", so = "sanctumophidia", mol = "mawoflorkhaj",
    hof = "hallsoffabrication", as = "asylumsanctorium", cr = "cloudrest", ss = "sunspire",
    ka = "kynesaegis", rg = "rockgrove", dsr = "dreadsailreef", se = "sanitysedge",
    lc = "lucentcitadel", oc = "osseincage",
}

Events.defaults = {
    enabled = false,          -- off on a new install (Albert's rule)
    event = nil,              -- the last pasted sign-up post, parsed (see Events.Parse)
    map = {},                 -- [name key] = "@account": the account you picked for a Discord name
    adGuilds = {},            -- [guildId] = true: Advertise puts the ad in that guild's chat box
    whisperText = GetString(SI_FURYSGUILDTOOLSET_HI_NAME_EVENT_IS_FORMING_UP),
    mailSubject = GetString(SI_FURYSGUILDTOOLSET_EVENT_IS_STARTING),
    mailText = GetString(SI_FURYSGUILDTOOLSET_HI_NAME_YOU_SIGNED_UP_FOR),
    -- Once the group forms: the ad for replacements, join now (1.12.1 wording from Albert).
    adText = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_FOR_EVENT_TIME_CP),
    -- 1.12.0: before the group forms, ads ask people to sign up for the slots nobody has taken.
    signupAdText = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_FOR_EVENT_TIME_CP_2),
    formUpMinutes = 15,       -- the group forms this many minutes before the start time
    -- 1.12.1: someone who types the invite code in a ticked guild's chat (or whispers it) gets
    -- a group invite (1.34.6: before the group forms too). Off on a new install.
    autoInvite = false,
    inviteCode = "X",        -- 1.13.2: was "+trial"
    -- 1.25.6 (Albert): while Invite by code is on and you lead the group, group members who
    -- have been offline this many minutes are removed from the group. Off on a new install.
    kickOffline = false,
    kickOfflineMinutes = 10,
    -- 2026.12.13.01: Weekly mail (EventsMail.lua): view, guild, ranks, draft, templates,
    -- reminders and the last mail sent, per guild. Filled in by Events:MailSV.
    mail = {},
}

-- Ad texts that were the default in an earlier version. A saved text still equal to one of
-- them was never changed, so it moves to the new default.
local OLD_DEFAULTS = {
    adText = { "LFM {need} for {event}{cp}. Whisper {me} for an invite!" },
    signupAdText = { "Sign up for {event}, {time}{cp}! Still open: {need}. Sign up in our Discord or whisper {me}." },
    inviteCode = { "+trial" },
}

local Invite = LibFury.Invite   -- 2026.12.13.21: Auto invite lives in LibFury now
local CODE_HOURS_AFTER_START = 2   -- the invite code works until this long after the start time
local MAX_GROUP = 12

Events.columns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_SIGNED_UP_AS), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_THE_ROLE_ON_THE_SIGN_UP) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NAME_ON_SHEET), width = 190, tip = GetString(SI_FURYSGUILDTOOLSET_THE_NAME_ON_THE_SIGN_UP) },
    { title = GetString(SI_LIBFURY_W_ACCOUNT), width = 190, tip = GetString(SI_FURYSGUILDTOOLSET_THEIR_ESO_ACCOUNT_MATCHED_TO_A) },
    -- 1.34.13: their guild rank
    { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 130, tip = GetString(SI_FURYSGUILDTOOLSET_THEIR_RANK_IN_YOUR_GUILD_IN) },
    { title = GetString(SI_FURYSGUILDTOOLSET_STATUS), width = 230, tip = GetString(SI_FURYSGUILDTOOLSET_IN_GROUP_ONLINE_IN_ONE_OF) },
    { title = GetString(SI_LIBFURY_W_GROUP_ROLE), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_THE_ROLE_THEY_PICKED_IN_THE) },
    { title = "CP", width = 70, tip = GetString(SI_FURYSGUILDTOOLSET_THEIR_CHAMPION_POINTS_WHILE_THEY_ARE) },
}

-- Text helpers ---------------------------------------------------------------------

local function Trim(text)
    return zo_strtrim(tostring(text or ""))
end

-- One Unicode code point as plain a-z / 0-9, or nil. Covers ASCII, the "fancy" math letters
-- Discord names often use (𝖩𝖮𝖤 is U+1D5A9...) and full-width letters.
local function AsciiFor(cp)
    if (cp >= 48 and cp <= 57) or (cp >= 97 and cp <= 122) then return string.char(cp) end
    if cp >= 65 and cp <= 90 then return string.char(cp + 32) end
    if cp >= 0x1D400 and cp <= 0x1D6A3 then return string.char(97 + ((cp - 0x1D400) % 52) % 26) end
    if cp >= 0x1D7CE and cp <= 0x1D7FF then return string.char(48 + (cp - 0x1D7CE) % 10) end
    if cp >= 0xFF21 and cp <= 0xFF3A then return string.char(97 + cp - 0xFF21) end
    if cp >= 0xFF41 and cp <= 0xFF5A then return string.char(97 + cp - 0xFF41) end
    if cp >= 0xFF10 and cp <= 0xFF19 then return string.char(48 + cp - 0xFF10) end
    return nil
end

-- "Marth Wolf" -> "marthwolf", "@Bmguyen18458" -> "bmguyen18458", "𝖩𝖮𝖤𝖲𝖲𝖠𝖭" -> "joessan".
-- Used to compare Discord names with account names.
-- 2026.12.11.14 (release checks: every window open normalized all ~1,700 names again, 65 ms):
-- each name's answer is remembered. A name always gives the same answer, so nothing can go stale.
local normSeen, normCount = {}, 0
local function Norm(text)
    local s = tostring(text or "")
    local seen = normSeen[s]
    if seen then return seen end
    local out, i, n = {}, 1, #s
    while i <= n do
        local c = s:byte(i)
        local cp, len
        if c < 0x80 then
            cp, len = c, 1
        elseif c >= 0xF0 then
            cp = (c % 8) * 262144 + ((s:byte(i + 1) or 128) % 64) * 4096 + ((s:byte(i + 2) or 128) % 64) * 64 + ((s:byte(i + 3) or 128) % 64)
            len = 4
        elseif c >= 0xE0 then
            cp = (c % 16) * 4096 + ((s:byte(i + 1) or 128) % 64) * 64 + ((s:byte(i + 2) or 128) % 64)
            len = 3
        elseif c >= 0xC0 then
            cp = (c % 32) * 64 + ((s:byte(i + 1) or 128) % 64)
            len = 2
        else
            cp, len = 0, 1
        end
        local ch = AsciiFor(cp)
        if ch then out[#out + 1] = ch end
        i = i + len
    end
    local result = table.concat(out)
    if normCount >= 20000 then normSeen, normCount = {}, 0 end   -- a cap, so it can't grow forever
    normSeen[s], normCount = result, normCount + 1
    return result
end
Events.Norm = Norm

-- Drops characters the game font can't show (emoji and other 4-byte characters).
local function Printable(text)
    return (tostring(text or ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", ""))
end

-- A line with leading symbols (emoji, bullets) removed, for spotting headers like "Tank (1 / 2)".
local function Bare(line)
    line = Printable(line):gsub("%[%+%]", "")
    line = line:gsub("^[^%w@%(]+", "")
    return Trim(line)
end

local function Fill(template, values)
    return (tostring(template or ""):gsub("{(%w+)}", function(key)
        local value = values[key]
        if value == nil then return "{" .. key .. "}" end
        return tostring(value)
    end))
end

-- The CP requirement in a text: "600 CP", "600cp", "CP 600", "CP: 1800+". 0 when none.
function Events.FindCP(text)
    local plain = " " .. tostring(text or ""):gsub("[\128-\255]+", " ") .. " "
    for number, after in plain:gmatch("(%d+)%s*[Cc][Pp](.)") do
        if not after:find("%a") then return tonumber(number) end
    end
    for before, number in plain:gmatch("(.)[Cc][Pp]%s*:?%s*(%d+)") do
        if not before:find("%a") then return tonumber(number) end
    end
    return 0
end

-- The event's start time as a timestamp. Reads (1.25.0):
--   Discord's own time as it shows on your screen: "Wednesday, November 25, 2026 20:00",
--   "November 25, 2026 8:00 PM", "25 November 2026 20:00" (your own time zone);
--   a sheet's Time: tag with the time zone written out: "Sat Nov 28 1:00 PM CT",
--   "2026-11-28 13:00 CT", "Nov 28 8pm EST", "Saturday 8:00 PM UTC+1" (the next Saturday),
--   "tomorrow 8pm CET";
--   a Discord time code: "<t:1795000000:F>".
-- No time zone: your own. No year: the one that puts it closest to now. nil when it can't be read.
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

-- 2026-12-23 (Albert): a sheet filled from the Calendar tab carries the Discord time code
-- "<t:1798311630:F>"; on screen it reads as your own date and time. Discord copies keep the code.
function Events.ShowTime(text)
    if not text then return nil end
    return (tostring(text):gsub("<t:(%d+)[^>]*>", function(ts)
        return (GT.Theme.OsDate("%a %b %d, %I:%M %p", tonumber(ts)):gsub(" 0", " "))
    end))
end

-- 2026.12.22.11 (Q219): the same for text other people read (guild chat, whispers). The clock is
-- yours, so the guild's time zone word saved with a Calendar event (" Central") goes behind it.
function Events.ChatTime(ev)
    local text = Events.ShowTime(ev.time)
    if text and ev.zone and tostring(ev.time):find("<t:%d+") then text = text .. ev.zone end
    return text
end

-- Returns the timestamp and the time zone name it used ("CT", or nil for your own).
function Events.StartTime(text, now)
    if not text or text == "" then return nil end
    now = now or GetTimeStamp()
    local code = tostring(text):match("<t:(%d+)")
    if code then return tonumber(code), "Discord" end
    local lower = " " .. zo_strlower(Printable(text)):gsub("[\128-\255]+", " ") .. " "

    -- Time of day: "20:00", "8:00 PM", "8pm", "8 p.m."
    local hour, minute
    local h, m = lower:match("(%d%d?):(%d%d)")
    local half
    if h then
        half = lower:match("%d:%d%d%s*([ap])%.?m[^%a]")
    else
        h, half = lower:match("[^%d:](%d%d?)%s*([ap])%.?m[^%a]")
        m = "0"
    end
    if not h then return nil end
    hour, minute = tonumber(h), tonumber(m)
    if half == "p" and hour < 12 then hour = hour + 12 elseif half == "a" and hour == 12 then hour = 0 end
    if hour > 23 or minute > 59 then return nil end

    local zone, zoneName = ZoneIn(lower)

    -- The date: "2026-11-28", "November 28, 2026", "Nov 28", "28 November 2026", "11/28/2026".
    local year, month, day
    -- 1.25.1: "2026.11.26" and "2026/11/26" too (the game read a dotted date as today).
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
        -- 1.25.1: not the hour of "26 nov 14:00" ("nov 14").
        for name, dd, colon, rest in lower:gmatch("(%a+)%.?%s+(%d+)(:?)%a*,?%s*(%d*)") do
            if MonthOf(name) and #dd <= 2 and colon == "" then
                month, day = MonthOf(name), tonumber(dd)
                if #rest == 4 then year = tonumber(rest) end
                break
            end
        end
    end
    if not month then
        for dd, name, rest in lower:gmatch("(%d+)%a*%.?%s+(%a+)%.?,?%s*(%d*)") do
            if MonthOf(name) and #dd <= 2 then
                month, day = MonthOf(name), tonumber(dd)
                if #rest == 4 then year = tonumber(rest) end
                break
            end
        end
    end
    if not month then
        local m2, d2, y2 = lower:match("[^%d](%d%d?)/(%d%d?)/?(%d*)")
        if m2 then
            month, day = tonumber(m2), tonumber(d2)
            -- "26/11/2026": day first.
            if month > 12 and day <= 12 then month, day = day, month end
            if #y2 == 4 then year = tonumber(y2) elseif #y2 == 2 then year = 2000 + tonumber(y2) end
        end
    end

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

    -- 1.25.1: a date written some other way is an error, not today.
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
    if offset == math.floor(offset) then return string.format("UTC%s%d", offset > 0 and "+" or "-", math.abs(offset)) end
    return "UTC"
end

-- Reading a sign-up sheet --------------------------------------------------------------------
-- 1.25.0: any guild's sheet, not only sesh posts.
--   Line 1 is the title (unless it's already a sign-up line).
--   Tags: "Time: Sat Nov 28 8:00 PM CT", "CP: 600", "Duration: 2 hours". Unknown lines are ignored.
--   sesh's own layout: "Time" on one line and the date on the next.
--   Role sections: "Tank (1 / 2)" (have / need) with one name per line under it. Role names
--   with Tank, Heal or DPS in them are those group roles; others are the sheet's own roles.
--   Standby, Tentative, Absent and sesh's Fills are never roles.
--   Free-form sheets, best effort: one role per line ("MT: @Briar", "DD @Rumple",
--   "R Plar: @Revan (Cantgetright86)", "DD" for an open slot). A boss-by-boss layout that
--   repeats the roles without names only counts the first set.

local LABELS = { time = true, duration = true, ["repeat"] = true, ["repeats"] = true, ["when"] = true }

local TAGS = {
    time = "time", when = "time", start = "time", starts = "time", ["start time"] = "time", ["date and time"] = "time",
    date = "date", day = "date",
    cp = "cp", ["min cp"] = "cp", ["minimum cp"] = "cp", ["cp required"] = "cp", ["cp requirement"] = "cp", ["champion points"] = "cp",
    duration = "duration", length = "duration", ["repeat"] = "repeat", repeats = "repeat",
    leader = "leader", lead = "leader", ["raid lead"] = "leader", ["raid leader"] = "leader", host = "leader",
    ["hosted by"] = "leader", ["run by"] = "leader", organizer = "leader", organiser = "leader", contact = "leader",
    whisper = "leader", dm = "leader", msg = "leader", ping = "leader",
}

-- First word of a role name, short forms included ("MT", "GH", "DD3", "Off-Heal").
local ROLE_WORDS = {
    tank = "tank", tanks = "tank", mt = "tank", ot = "tank", maintank = "tank", offtank = "tank",
    heal = "heal", heals = "heal", healer = "heal", healers = "heal", gh = "heal", kh = "heal", offheal = "heal",
    dps = "dps", dd = "dps", dds = "dps", parse = "dps", parses = "dps", damage = "dps", mdps = "dps", rdps = "dps",
}
-- With a number after it only: "H1", "T2".
local NUMBERED_ROLE_WORDS = { h = "heal", t = "tank", d = "dps" }
-- Never roles (Albert, 1.25.0).
local RESERVED_WORDS = {
    standby = "standby", tentative = "standby", maybe = "standby", bench = "standby", reserve = "standby",
    reserves = "standby", backup = "standby", backups = "standby", fill = "standby", fills = "standby",
    filler = "standby", fillers = "standby", late = "standby", sub = "standby", subs = "standby",
    absent = "out", declined = "out", decline = "out",
    -- 2026.12.09.10 (Albert): sesh's "Waitlisted (3)" under a role column is that role's waitlist.
    waitlist = "standby", waitlisted = "standby", waitlists = "standby", waiting = "standby",
}
local SIDE_WORDS = { l = true, r = true, left = true, right = true }

local function LabelWords(label)
    local text = Printable(label):gsub("%b()", " "):gsub("%b[]", " ")
    local words = {}
    for word in text:gmatch("[%w%-']+") do
        if word:find("%w") then words[#words + 1] = word end
    end
    return words
end

-- "R Plar (MA/PA)" -> "Plar": the role name without side markers, numbers and notes.
local function CleanLabel(label)
    local words = {}
    for _, word in ipairs(LabelWords(label)) do
        if not SIDE_WORDS[zo_strlower(word)] and not word:match("^%d+$") then words[#words + 1] = word end
    end
    local text = table.concat(words, " ")
    if #text > 30 then text = text:sub(1, 30) end
    return text
end

-- The kind of a role name: "tank", "heal", "dps", "standby", "out", or nil for the sheet's own
-- roles. Also the section name to show ("DD" for "DD3", "MT", "Plar").
local function RoleOf(label)
    local words = LabelWords(label)
    for _, word in ipairs(words) do
        local reserved = RESERVED_WORDS[zo_strlower(word)]
        if reserved then return reserved, word end
    end
    local i = 1
    while words[i] and (SIDE_WORDS[zo_strlower(words[i])] or words[i]:match("^%d+$")) do i = i + 1 end
    local word = words[i]
    if word then
        local stem, digits = zo_strlower(word):gsub("[%-']", ""):match("^(%a+)(%d*)$")
        local kind = stem and (ROLE_WORDS[stem] or (digits ~= "" and NUMBERED_ROLE_WORDS[stem]))
        if kind then return kind, (word:gsub("%d+$", "")) end
    end
    local low = zo_strlower(table.concat(words, " "))
    if low:find("tank") then return "tank", CleanLabel(label) end
    if low:find("heal") then return "heal", CleanLabel(label) end
    if low:find("dps") then return "dps", CleanLabel(label) end
    return nil
end

-- A sesh-style section name's kind ("Tanks", "Damage Dealers", "Can't make it").
local function KindOf(name)
    local kind = RoleOf(name)
    if kind then return kind end
    local low = zo_strlower(name)
    if low:find("^dd") or low:find("damage") then return "dps" end
    if low:find("standby") or low:find("wait") or low:find("bench") or low:find("reserve") or low:find("tentative") or low:find("maybe")
        or low:find("backup") or low:find("fill") then return "standby" end
    if low:find("absent") or low:find("declin") or low:find("can'?t") or low:find("cannot") or low:find("not ")
        or low == "no" then return "out" end
    return "any"
end

local BARE_HEADERS = {
    standby = true, bench = true, reserve = true, reserves = true, tentative = true, maybe = true,
    late = true, backup = true, backups = true, absent = true, declined = true, fills = true,
    waitlist = true, waitlisted = true, waiting = true,
    -- 1.25.3 (Albert): classes and other events with no roles, just sign-ups.
    attending = true, attendees = true,
}

-- "Tank (1 / 2)" -> "Tank", 1, 2. "Attendees (4)" -> "Attendees", 4, nil. "Tanks:" -> "Tanks".
-- Otherwise nil.
local function Header(line)
    local bare = Bare(line)
    local name, count, max = bare:match("^(.-)%s*%(%s*(%d+)%s*/%s*(%d+)%s*%)$")
    if not name then
        name, count = bare:match("^(.-)%s*%(%s*(%d+)%s*%)$")
    end
    if not name then
        local plain = zo_strtrim((bare:gsub(":$", "")))
        -- 1.16.11: sesh leaves the count off an empty section at the end ("Standby").
        if BARE_HEADERS[zo_strlower(plain)] then return plain, nil, nil end
        -- 1.25.0: "Tanks:" alone on a line, names below.
        if bare:find(":$") and #plain <= 20 and RoleOf(plain) then return plain, nil, nil end
        return nil
    end
    if name == "" or #name > 40 or not name:find("%a") then return nil end
    return name, tonumber(count), max and tonumber(max) or nil
end

-- "Time: Sat 8 PM CT" -> "time", "Sat 8 PM CT". nil when the label isn't a known tag.
local function Tag(line)
    local label, value = Bare(line):match("^([^:]-)%s*:%s*(.-)$")
    if not label then return nil end
    local tag = TAGS[zo_strlower(Trim(label:gsub("%*", "")))]
    if not tag then return nil end
    return tag, Trim(Printable(value):gsub("%*", ""))
end

local PRONOUNS = {
    he = true, him = true, his = true, she = true, her = true, hers = true, they = true, them = true,
    theirs = true, it = true, its = true, xe = true, xem = true, ze = true, zir = true, any = true, all = true,
}
local function IsPronouns(parens)
    local inner = zo_strlower(parens:sub(2, -2))
    local any = false
    for word in inner:gmatch("[^/%s]+") do
        if not PRONOUNS[word] then return false end
        any = true
    end
    return any and inner:find("/") ~= nil
end

-- "Furyous (Albert)" -> { raw =, base = "Furyous", nick = "Albert", key = "furyous" }
-- 1.25.0: "@The Last Minute (@MinuteHook)" -> account = "@MinuteHook"; "[Lion]" group tags and
-- pronouns "(he/they)" dropped; "Staff | ewilliam" and "barzel or sabayor" try each part too.
local function Person(raw)
    raw = Trim(Printable(raw))
    raw = raw:gsub("%b[]", "")
    raw = raw:gsub("%s*%b()", function(parens) if IsPronouns(parens) then return "" end end)
    raw = Trim(raw:gsub("%s%s+", " "))
    raw = raw:gsub("^%d+[%.%)]%s+", "")
    raw = raw:gsub("^[%-%*]%s+", "")
    raw = Trim((raw:gsub("^\226\128\162%s*", "")))
    local base, nick = raw:match("^(.-)%s*%((.-)%)$")
    base = Trim(base or raw)
    -- "sshogrin, barcabeagle, (sho)": one sign-up whose Discord name lists several names
    -- (1.16.11). The first is the name, the others are tried for the account too.
    local alts = {}
    if base:find(",", 1, true) then
        local parts = {}
        for part in (base .. ","):gmatch("([^,]*),") do
            part = Trim(part)
            if part ~= "" then parts[#parts + 1] = part end
        end
        base = parts[1] or ""
        for i = 2, #parts do alts[#alts + 1] = Norm(parts[i]) end
    end
    if base:find("|", 1, true) then
        for part in base:gmatch("[^|]+") do alts[#alts + 1] = Norm(part) end
    end
    local low = zo_strlower(base)
    if low:find(" or ", 1, true) then
        local s = 1
        while true do
            local a, b = low:find(" or ", s, true)
            alts[#alts + 1] = Norm(base:sub(s, (a or 0) - 1))
            if not a then break end
            s = b + 1
        end
    end
    local account
    if nick and nick:match("^@[^%s]+$") then account = nick end
    local key = Norm(base)
    if key == "" then key = zo_strlower(base) end
    return { raw = raw, base = base, nick = nick and Trim(nick) or nil, key = key, alts = alts, account = account }
end

-- "@Revan (Cantgetright86), @Suki" -> { "@Revan (Cantgetright86)", "@Suki" }: a new name starts at
-- each @ or comma outside brackets.
local function SplitNames(text)
    local names, current, depth = {}, {}, 0
    local function Push()
        local name = Trim(table.concat(current))
        if name ~= "" and name:find("[%w\128-\255]") then names[#names + 1] = name end
        current = {}
    end
    for i = 1, #text do
        local c = text:sub(i, i)
        if c == "(" or c == "[" then depth = depth + 1 elseif (c == ")" or c == "]") and depth > 0 then depth = depth - 1 end
        if depth == 0 and c == "@" and Trim(table.concat(current)) ~= "" then Push() end
        if depth == 0 and c == "," then Push() else current[#current + 1] = c end
    end
    Push()
    return names
end

-- A free-form sign-up line: "MT: @Briar", "DD @Rumple", "R Plar: @Revan", or a role alone ("DD",
-- an open slot). Returns the role label, the text after it (names), and the kind (nil = the
-- sheet's own role). nil when the line isn't one.
local function RoleLine(line, afterRoles)
    if Trim(line):sub(1, 1) == "/" then return nil end   -- "/w @leader x"
    local text = Bare(line)
    if text == "" then return nil end
    -- "Label: names"
    local label, rest = text:match("^([^:@]-)%s*:%s*(.*)$")
    if label and label ~= "" and #label <= 40 and label:find("%a") then
        local kind = RoleOf(label)
        if rest:sub(1, 1) == "@" then
            if kind or #LabelWords(label) <= 4 then return label, rest, kind end
            return nil
        end
        if kind then return label, rest, kind end
        return nil
    end
    -- "Label @name"
    local pre, names = text:match("^([^@]-)%s*(@.*)$")
    if pre and pre ~= "" and #pre <= 40 and pre:find("%a") then
        local kind = RoleOf(pre)
        if kind or #LabelWords(pre) <= 4 then return pre, names, kind end
        return nil
    end
    -- A role alone, after other sign-up lines: an open slot ("DD", "MT (LE/PW/Naz)", "1 DD [Wama]").
    if afterRoles and not text:find("@") and #LabelWords(text) <= 4 then
        local kind = RoleOf(text)
        local words = LabelWords(text)
        local i = 1
        while words[i] and (SIDE_WORDS[zo_strlower(words[i])] or words[i]:match("^%d+$")) do i = i + 1 end
        local first = words[i] and zo_strlower(words[i]):gsub("[%-']", ""):match("^(%a+)%d*$")
        if kind and first and (ROLE_WORDS[first] or NUMBERED_ROLE_WORDS[first]) then return text, "", kind end
    end
    return nil
end

-- Reads a pasted sign-up sheet. Returns the event table, or nil and a reason.
function Events.Parse(text)
    local lines = {}
    for line in (tostring(text or ""):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = Trim(line) end

    local ev = { sections = {}, desc = {}, requirements = {}, pastedAt = GetTimeStamp() }
    local first
    for i, line in ipairs(lines) do
        if Bare(line) ~= "" then first = i; break end
    end
    if not first then return nil, GetString(SI_FURYSGUILDTOOLSET_THE_TEXT_IS_EMPTY) end

    -- sesh: Time, Duration and Repeat are a label line followed by the value.
    local valueLine = {}
    for i = first, #lines do
        local label = zo_strlower(Bare(lines[i]))
        if LABELS[label] then
            for j = i + 1, #lines do
                if lines[j] ~= "" then
                    valueLine[j] = true
                    local value = Trim(Printable(lines[j]):gsub("%[%+%]", ""):gsub("%s*%(in [^%)]*%)", ""))
                    if label == "time" or label == "when" then ev.time = ev.time or value
                    elseif label == "duration" then ev.duration = value
                    else ev.repeatText = value end
                    ev.sesh = true
                    break
                end
            end
        end
    end

    -- Line 1 is the title, unless it's already a sign-up line ("OT: @vamprave").
    local start = first + 1
    if Header(lines[first]) or RoleLine(lines[first], false) or Tag(lines[first]) then
        ev.title = "Sign-up sheet"
        start = first
    else
        ev.title = Bare(lines[first])
    end

    local tags = {}
    local section             -- the sesh-style section names go into
    local seenRoles = false   -- a section or sign-up line has been read: no more description
    local slots = {}          -- free-form sign-up lines: { label, kind, names, block }
    local block, blockNamed = 1, {}
    for i = start, #lines do
        local line = lines[i]
        local bare = Bare(line)
        local name, count, max = nil, nil, nil
        if not valueLine[i] and not LABELS[zo_strlower(bare)] then name, count, max = Header(line) end
        local tag, value = nil, nil
        if not name and not valueLine[i] then tag, value = Tag(line) end
        if valueLine[i] or LABELS[zo_strlower(bare)] then
            -- sesh label or its value: read above
        elseif tag then
            if value ~= "" then tags[tag] = tags[tag] or value end
        elseif name then
            local prev = section
            section = { name = name, kind = KindOf(name), count = count, max = max, people = {}, lines = {} }
            -- 2026.12.09.10 (Albert): sesh nests "Waitlisted (N)" under a role column, so it's the
            -- waitlist for the role above it ("DPS waitlist"). Like Standby it isn't a slot: not
            -- counted as missing, not invited. Standby itself is for people who can play any role.
            if zo_strlower(name):find("wait") then
                section.kind, section.max = "standby", nil
                if prev and not prev.waitFor and prev.kind ~= "standby" and prev.kind ~= "out" then
                    section.wait, section.waitFor = prev.kind, prev.name
                    section.name = prev.name .. " waitlist"
                else
                    section.name = "Waitlist"
                end
            elseif section.kind == "standby" then
                section.flex = true
            end
            ev.sections[#ev.sections + 1] = section
            seenRoles = true
        elseif bare == "" then
            block = block + 1
        elseif section then
            if line ~= "-" then section.lines[#section.lines + 1] = line end
        else
            local label, rest, kind = RoleLine(line, seenRoles)
            if label then
                slots[#slots + 1] = { label = label, rest = rest, kind = kind, block = block, alone = not Bare(line):find("[:@]") }
                seenRoles = true
            else
                if not seenRoles then ev.desc[#ev.desc + 1] = Printable(line) end
                block = block + 1   -- a heading like "Portal 1/Right Slayer" or "Chimera"
            end
        end
    end

    -- sesh-style sections: one sign-up per line. A line is split at commas into several people
    -- only when the section's count says there are more people than lines (1.16.11: "sshogrin,
    -- barcabeagle, (sho)" is one tank in "Tank (2 / 2)").
    for _, sec in ipairs(ev.sections) do
        local split = not sec.count or #sec.lines < sec.count
        for _, line in ipairs(sec.lines) do
            local parts = {}
            if split then
                for part in (line .. ","):gmatch("([^,]+),") do parts[#parts + 1] = part end
            else
                parts[1] = line
            end
            for _, part in ipairs(parts) do
                local person = Person(part)
                if person.base ~= "" and person.base ~= "-" then sec.people[#sec.people + 1] = person end
            end
        end
        sec.lines = nil
    end

    -- Free-form sign-up lines. When the sheet writes names with @, text after a role without
    -- an @ is a note ("DD ZK"), not a name. A block of role lines with no names at all, in a
    -- sheet that has names, is the same group again for a later boss: not counted.
    if #slots > 0 then
        local usesAt = false
        for _, slot in ipairs(slots) do
            slot.names = {}
            if slot.rest:find("@") then usesAt = true end
        end
        local anyNamed = false
        for _, slot in ipairs(slots) do
            local rest = Trim(slot.rest)
            if rest:find("@") then
                slot.names = SplitNames(rest:sub((rest:find("@"))))
            elseif not usesAt and rest ~= "" then
                slot.names = SplitNames(rest)
            end
            if #slot.names > 0 then
                anyNamed = true
                blockNamed[slot.block] = true
            end
        end
        -- A role word alone ("DD") is an open slot only for a role that has names elsewhere on
        -- the sheet; otherwise it's a note ("parse" under a name).
        local namedRole = {}
        for _, slot in ipairs(slots) do
            if #slot.names > 0 and slot.kind then
                local _, shown = RoleOf(slot.label)
                namedRole[zo_strlower(shown)] = true
            end
        end
        local byName = {}
        for _, slot in ipairs(slots) do
            local counts = #slot.names > 0 or not anyNamed or blockNamed[slot.block]
            if counts and #slot.names == 0 and slot.alone and anyNamed then
                local _, shown = RoleOf(slot.label)
                counts = shown ~= nil and namedRole[zo_strlower(shown)] == true
            end
            if counts then
                local kind, roleName = slot.kind, nil
                if kind then
                    local _, shown = RoleOf(slot.label)
                    roleName = shown
                end
                roleName = roleName or CleanLabel(slot.label)
                if roleName == "" then roleName = "Sign-up" end
                local sec = byName[zo_strlower(roleName)]
                if not sec then
                    sec = { name = roleName, kind = kind or "any", people = {}, max = 0, freeform = true }
                    byName[zo_strlower(roleName)] = sec
                    ev.sections[#ev.sections + 1] = sec
                end
                for _, raw in ipairs(slot.names) do
                    local person = Person(raw)
                    if person.base ~= "" then sec.people[#sec.people + 1] = person end
                end
                sec.max = sec.max + math.max(1, #slot.names)
            end
        end
        for _, sec in ipairs(ev.sections) do
            if sec.freeform then
                if sec.kind == "standby" or sec.kind == "out" then sec.max = nil end
                sec.count = #sec.people
            end
        end
        ev.freeform = true
    end

    if #ev.sections == 0 then
        return nil, GetString(SI_FURYSGUILDTOOLSET_NO_SIGN_UPS_FOUND_COPY_THE)
    end

    -- Tags.
    if tags.time then
        ev.time = tags.date and (tags.date .. " " .. tags.time) or tags.time
    elseif tags.date then
        ev.time = tags.date
    end
    ev.duration = ev.duration or tags.duration
    ev.repeatText = ev.repeatText or tags["repeat"]
    ev.leader = tags.leader
    ev.cpTag = tags.cp and Events.FindCP("CP " .. tags.cp) or nil
    if ev.cpTag == 0 then ev.cpTag = nil end

    -- CP: the CP: tag, or "160 CP", "CP 160", "CP: 1800+" in the description.
    -- 1.16.3: no %f patterns (the game read "600 CP" as no CP), and odd spaces or symbols
    -- (Discord's non-breaking spaces, emoji) count as spaces.
    ev.minCP = ev.cpTag or Events.FindCP(table.concat(ev.desc, "\n"))

    -- Requirements: the short lines under a line that says "required" or "requirements".
    local inList = false
    for _, line in ipairs(ev.desc) do
        local low = zo_strlower(line)
        if low:find("requir") then
            inList = true
        elseif inList then
            local bare = Bare(line)
            if bare == "" or #bare > 40 then
                if #ev.requirements > 0 then inList = false end
            elseif not bare:find("%d+%s*[Cc][Pp]") then
                ev.requirements[#ev.requirements + 1] = bare
            end
        end
    end
    return ev
end

-- Settings and lifecycle ---------------------------------------------------------------

function Events:Initialize(sv)
    self.sv = sv
    -- 2026.12.13.21: Auto invite moved to LibFury (it starts turned off at every login there).
    -- These were only on for a run; the settings below are handed over once by InitInvite.
    sv.autoInvite, sv.codeSize, sv.codeDynamic = nil, nil, nil
    for key, olds in pairs(OLD_DEFAULTS) do
        for _, old in ipairs(olds) do
            if sv[key] == old then sv[key] = Events.defaults[key] end
        end
    end
    self:RegisterTab()
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_EventsInput, false)
    -- 1.34.50 (Albert): a button that opens the calendar, for windows that ask for a date and time.
    self.inputPick = GT.Theme.Button("FurysGuildToolset_EventsInputPick", FurysGuildToolset_EventsInput, GetString(SI_FURYSGUILDTOOLSET_PICK_ON_A_CALENDAR),
        function() if self.input and self.input.pick then self.input.pick() end end,
        GetString(SI_FURYSGUILDTOOLSET_OPENS_A_CALENDAR_TO_CLICK_THE))
    self.inputPick:SetDimensions(210, 28)
    self.inputPick:SetAnchor(BOTTOMLEFT, FurysGuildToolset_EventsInput, BOTTOMLEFT, 16, -14)
    self.inputPick:SetHidden(true)
    FurysGuildToolset_EventsInputTextBox:SetMaxInputChars(MAX_PASTE)
    FurysGuildToolset_EventsInputTextBox:SetMultiLine(true)
    FurysGuildToolset_EventsInputTextBox:SetNewLineEnabled(true)
    self:RegisterWatch()
    self:InitInvite()
    self:InitializeMail()   -- 2026.12.13.01: Weekly mail (EventsMail.lua)
end

-- Group and online changes refresh the tab while it's showing. Only while the feature is on.
local WATCH_EVENTS = {
    EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_UPDATE,
    EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_GUILD_MEMBER_PLAYER_STATUS_CHANGED, EVENT_FRIEND_PLAYER_STATUS_CHANGED,
}

function Events:RegisterWatch()
    -- 1.34.67: the Group Finder listing answer, only while Events is turned on.
    if self.sv.enabled then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_EventsListing", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT,
            function(_, result) self:OnListingResult(result) end)
    else
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_EventsListing", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT)
    end
    for i, event in ipairs(WATCH_EVENTS) do
        local name = "FurysGuildToolset_EventsWatch" .. i
        EVENT_MANAGER:UnregisterForEvent(name, event)
        if self.sv.enabled then
            EVENT_MANAGER:RegisterForEvent(name, event, function() self:QueueRefresh() end)
        end
    end
end

function Events:QueueRefresh()
    if self.refreshQueued then return end
    self.refreshQueued = true
    zo_callLater(function()
        self.refreshQueued = false
        if GT.Report.currentTab == "events" then GT.Report:RefreshIfShown() end
    end, REFRESH_DELAY_MS)
end

function Events:SetEnabled(on)
    self.sv.enabled = on
    self:RegisterWatch()
    Invite:HostChanged()
    self:RegisterMailReminder()
    GT.Report:RefreshIfShown()
end

-- Who is who -----------------------------------------------------------------------------

-- Everyone in your guilds and on your friends list, by Norm(account): { name, status, secs }.
-- Online beats offline when someone is in several guilds.
function Events:BuildIndex()
    local index = {}
    local size = 0
    local function Add(name, status, secs, note)
        local key = Norm(name)
        local known = index[key]
        if not known then
            size = size + 1
            index[key] = { name = name, status = status, secs = secs or 0, notes = note and { note } or {}, ranks = {} }
        else
            if known.status == PLAYER_STATUS_OFFLINE and status ~= PLAYER_STATUS_OFFLINE then
                known.status = status
                known.secs = 0
            elseif status == PLAYER_STATUS_OFFLINE and known.status == PLAYER_STATUS_OFFLINE then
                known.secs = math.min(known.secs, secs or known.secs)
            end
            if note then known.notes[#known.notes + 1] = note end
        end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        for i = 1, GetNumGuildMembers(guildId) do
            local name, note, rankIndex, status, secs = GetGuildMemberInfo(guildId, i)
            Add(name, status, secs, note ~= "" and note or nil)
            -- 1.34.13: their rank in each of your guilds, for the Rank column
            local ranks = index[Norm(name)].ranks
            ranks[#ranks + 1] = { guildId = guildId, rank = GetFinalGuildRankName(guildId, rankIndex) }
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status, secs = GetFriendInfo(i)
        Add(name, status, secs)
    end
    self.indexSize = size
    return index
end

-- Who is in your group, by Norm(account): { name, role, cp, online }. You count even when solo.
function Events:BuildGroup()
    local group, count = {}, 0
    local size = GetGroupSize()
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then
            local name = GetUnitDisplayName(tag)
            group[Norm(name)] = { name = name, role = GetGroupMemberSelectedRole(tag), cp = GetUnitChampionPoints(tag), online = IsUnitOnline(tag) }
            count = count + 1
        end
    end
    local me = GetDisplayName()
    if not group[Norm(me)] then
        group[Norm(me)] = { name = me, role = GetSelectedLFGRole(), cp = GetUnitChampionPoints("player"), online = true }
        count = count + 1
    end
    return group, count
end

-- The @account for a sign-up: the one you picked, the one written as "Name (@Account)", a match
-- by name, a close match when only one account fits (1.25.0), or the @name as written.
-- Returns account, how ("picked", "post", "name", "guess") or nil.
-- 1.25.0: an @name on a sheet is often a Discord mention (@Rumple), not an ESO account, so it's
-- looked up like any other name first.
local GUESS_MIN = 5
function Events:AccountFor(person, index, group)
    local picked = self.sv.map[person.key]
    if picked and picked ~= "" then return picked, "picked" end
    if person.account then return person.account, "post" end
    local keys = { person.key }
    for _, alt in ipairs(person.alts or {}) do keys[#keys + 1] = alt end
    if person.nick then keys[#keys + 1] = Norm(person.nick) end
    -- Someone already in the group wins over a guild member with a matching name.
    for _, key in ipairs(keys) do
        if key ~= "" and group[key] then return group[key].name, "name" end
    end
    for _, key in ipairs(keys) do
        if key ~= "" and index[key] then return index[key].name, "name" end
    end
    local guess = self:Guess(keys, index, group)
    if guess then return guess, "guess" end
    if person.base:sub(1, 1) == "@" and not person.base:find(" ", 1, true) then return person.base, "post" end
    return nil
end

-- The one account whose name holds one of the keys ("bearoftamriel" ->
-- @TheBearOfTamriel). nil when none or several fit. Remembered for a minute per key.
function Events:Guess(keys, index, group)
    local cache = self.guessCache
    if not cache or GetTimeStamp() - cache.at >= 60 or cache.size ~= self.indexSize then
        cache = { size = self.indexSize, at = GetTimeStamp(), found = {} }
        self.guessCache = cache
    end
    for _, key in ipairs(keys) do
        if #key >= GUESS_MIN then
            local found = cache.found[key]
            if found == nil then
                found = false
                local hit, many = nil, false
                local function Try(accountKey, name)
                    if accountKey:find(key, 1, true) then
                        if hit and hit ~= name then many = true end
                        hit = name
                    end
                end
                for accountKey, member in pairs(group) do Try(accountKey, member.name) end
                if not hit then
                    for accountKey, entry in pairs(index) do
                        Try(accountKey, entry.name)
                        if many then break end
                    end
                end
                if hit and not many then found = hit end
                cache.found[key] = found
            end
            if found then return found end
        end
    end
    return nil
end

-- Up to four accounts that look like this Discord name, for the right-click menu.
function Events:Suggestions(person, index)
    local found, seen = {}, {}
    local keys = { person.key }
    if person.nick then keys[#keys + 1] = Norm(person.nick) end
    local function Try(name)
        if #found < 4 and not seen[name] then
            seen[name] = true
            found[#found + 1] = name
        end
    end
    for _, key in ipairs(keys) do
        if #key >= 4 then
            for accountKey, entry in pairs(index) do
                if accountKey:find(key, 1, true) or (#accountKey >= 4 and key:find(accountKey, 1, true)) then Try(entry.name) end
            end
            for _, entry in pairs(index) do
                for _, note in ipairs(entry.notes) do
                    if Norm(note):find(key, 1, true) then Try(entry.name) end
                end
            end
        end
    end
    table.sort(found)
    return found
end

-- note: added to the chat line, like " (checked: in nUber, online)".
function Events:SetAccount(person, account, note)
    self.cache = nil
    account = U.NormalizeName(account)
    -- "" too: NormalizeName leaves an empty name empty (1.21.0; Forget used to save "").
    if account == "" or account == "@" then
        self.sv.map[person.key] = nil
        U.Print(GetString(SI_FURYSGUILDTOOLSET_FORGOT_THE_ACCOUNT_FOR), person.base)
    else
        self.sv.map[person.key] = account
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NOW_MATCHED_TO), person.base, account, note or "")
    end
    GT.Report:RefreshIfShown()
end

-- The state of the event right now ------------------------------------------------------

local function StatusText(info, entry)
    if info.inGroup then
        local text = GetString(SI_FURYSGUILDTOOLSET_IN_GROUP)
        if entry.role and info.groupRole ~= LFG_ROLE_INVALID and info.groupRole ~= entry.role then
            text = string.format(GetString(SI_FURYSGUILDTOOLSET_IN_GROUP_AS), ROLE_NAME[info.groupRole] or "?")
        end
        if not info.online then text = text .. GetString(SI_FURYSGUILDTOOLSET_DISCONNECTED) end
        return text
    end
    if not info.account then return GetString(SI_FURYSGUILDTOOLSET_NO_ACCOUNT_MATCHED_RIGHT_CLICK_TO) end
    if not info.status then return GetString(SI_FURYSGUILDTOOLSET_NOT_IN_YOUR_GUILDS_OR_FRIENDS) end
    if info.status == PLAYER_STATUS_OFFLINE then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OFFLINE_FOR), U.FormatDuration(info.secs))
    end
    if info.status == PLAYER_STATUS_AWAY then return GetString(SI_FURYSGUILDTOOLSET_ONLINE_AWAY_NOT_IN_GROUP) end
    if info.status == PLAYER_STATUS_DO_NOT_DISTURB then return GetString(SI_FURYSGUILDTOOLSET_ONLINE_BUSY_NOT_IN_GROUP) end
    return GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOT_IN_GROUP)
end

-- Everything the tab and the buttons need: one entry per sign-up, the walk-ins, counts and
-- open slots. Built fresh each time (group and online status change all the time).
function Events:State()
    local ev = self.sv.event
    if not ev then return nil end
    -- The tab title, summary and rows all ask in the same refresh: build it once per frame.
    local frame = GetFrameTimeMilliseconds()
    if self.cache and self.cacheFrame == frame and self.cache.ev == ev then return self.cache end
    local state = self:BuildState(ev)
    self.cache, self.cacheFrame = state, frame
    return state
end

function Events:BuildState(ev)
    -- 1.16.4: read the CP again every time, so a post pasted with an older version gets it too.
    ev.minCP = ev.cpTag or Events.FindCP(table.concat(ev.desc, "\n"))
    local index = self:BuildIndex()
    local group, groupCount = self:BuildGroup()
    local state = { ev = ev, entries = {}, walkIns = {}, missing = {}, open = {}, here = {}, groupCount = groupCount, index = index }
    local matched = {}
    local roleCount = {}
    for _, member in pairs(group) do roleCount[member.role] = (roleCount[member.role] or 0) + 1 end

    for _, section in ipairs(ev.sections) do
        state.here[section] = 0
        for _, person in ipairs(section.people) do
            local account, how = self:AccountFor(person, index, group)
            local key = account and Norm(account) or nil
            local member = key and group[key] or nil
            local known = key and index[key] or nil
            local info = {
                person = person, section = section, account = account, how = how,
                inGroup = member ~= nil, groupRole = member and member.role or nil, cp = member and member.cp or nil,
                online = member and member.online or nil,
                status = known and known.status or nil, secs = known and known.secs or 0,
            }
            info.statusText = StatusText(info, { role = ROLE_OF_KIND[section.wait or section.kind] })
            if key then matched[key] = true end
            if member then state.here[section] = state.here[section] + 1 end
            state.entries[#state.entries + 1] = info
            if not member and section.kind ~= "standby" and section.kind ~= "out" then state.missing[#state.missing + 1] = info end
        end
    end

    for key, member in pairs(group) do
        if not matched[key] then
            state.walkIns[#state.walkIns + 1] = { account = member.name, inGroup = true, groupRole = member.role, cp = member.cp, online = member.online }
        end
    end
    table.sort(state.walkIns, function(a, b) return a.account < b.account end)

    -- Two counts of open slots (1.12.0):
    -- openSignup: the sign-up slots nobody has taken. A role's limit minus the people signed up
    --   for it, minus anyone in your group who didn't sign up but plays that role. Sign-ups who
    --   aren't here yet keep their slot. For ads before the group forms ("sign up").
    -- openNow: the slots nobody in your group fills now. A role's limit minus the people in your
    --   group playing that role, so no-shows count as open. For ads once the group forms
    --   ("replacements, join now").
    -- A section with no role (Attendees) and a limit counts everyone.
    local walkInRole = {}
    for _, info in ipairs(state.walkIns) do walkInRole[info.groupRole] = (walkInRole[info.groupRole] or 0) + 1 end
    local maxOf, signedOf = {}, {}
    local anyMax, anySigned = 0, 0
    for _, section in ipairs(ev.sections) do
        if section.max then
            if ROLE_OF_KIND[section.kind] then
                maxOf[section.kind] = (maxOf[section.kind] or 0) + section.max
                signedOf[section.kind] = (signedOf[section.kind] or 0) + #section.people
            elseif section.kind == "any" then
                anyMax = anyMax + section.max
                anySigned = anySigned + #section.people
            end
        end
    end
    state.openSignup, state.openNow = {}, {}
    for kind, max in pairs(maxOf) do
        local role = ROLE_OF_KIND[kind]
        state.openSignup[kind] = math.max(0, max - signedOf[kind] - (walkInRole[role] or 0))
        state.openNow[kind] = math.max(0, max - (roleCount[role] or 0))
    end
    if anyMax > 0 then
        state.openSignup.any = math.max(0, anyMax - anySigned - #state.walkIns)
        state.openNow.any = math.max(0, anyMax - groupCount)
    end
    -- Which one fits now: replacements from the time the group forms (start time minus the
    -- "forms up" minutes in the settings), sign-ups before that or when the time can't be read.
    state.startTs = Events.StartTime(ev.time)
    state.formUpTs = state.startTs and (state.startTs - (self.sv.formUpMinutes or 15) * 60)
    state.mode = (state.formUpTs and GetTimeStamp() >= state.formUpTs) and "now" or "signup"
    state.open = state.mode == "now" and state.openNow or state.openSignup
    state.roleCount = roleCount
    return state
end

-- "1 tank, 2 healers, 7 DPS", or "" when no section has a limit. open: state.openSignup or
-- state.openNow (default: the one that fits now).
function Events:NeedText(state, open)
    open = open or state.open
    local parts = {}
    for _, kind in ipairs({ "tank", "heal", "dps" }) do
        local n = open[kind]
        if n and n > 0 then parts[#parts + 1] = string.format("%d %s", n, NEED_WORDS[kind][n == 1 and 1 or 2]) end
    end
    if open.any and open.any > 0 then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_MORE), open.any) end
    return table.concat(parts, ", ")
end

-- "3d 4h 30m from now", "starting now" or "started 10m ago": the same for everyone, whatever
-- their time zone (1.13.1). Counted when the text is made.
local function Relative(ts)
    local diff = ts - GetTimeStamp()
    local secs = math.abs(diff)
    if secs < 60 then return GetString(SI_FURYSGUILDTOOLSET_STARTING_NOW) end
    local days, hours, minutes = math.floor(secs / 86400), math.floor(secs % 86400 / 3600), math.floor(secs % 3600 / 60)
    local parts = {}
    if days > 0 then parts[#parts + 1] = days .. "d" end
    if hours > 0 then parts[#parts + 1] = hours .. "h" end
    if minutes > 0 then parts[#parts + 1] = minutes .. "m" end
    local text = table.concat(parts, " ")
    return string.format(GetString(diff > 0 and SI_FURYSGUILDTOOLSET_TIME_FROM_NOW or SI_FURYSGUILDTOOLSET_STARTED_TIME_AGO), text)
end

-- 2026.12.19.07 (Albert: an ad for "Saturday Vet Training Trials" got "which Trial?"): the trial
-- the post names (full name like "Rockgrove", or a short name like vRG), as "vRG" (or "nRG" for
-- Normal, read the same way as the Group Finder listing). nil when the post names none, or when
-- the title already names it.
local function TrialTag(ev)
    local titleFlat = Norm(zo_strlower(ev.title or ""))
    local flat = Norm(zo_strlower((ev.title or "") .. "\n" .. table.concat(ev.desc or {}, "\n")))
    local veteran, aliases = Events.WantsVeteran(ev)
    local code, at
    for short, full in pairs(TRIAL_ALIASES) do
        local pos = flat:find(full, 1, true)
        if pos and (not at or pos < at) then code, at = short, pos end
        for _, seen in ipairs(aliases) do
            if seen == full and not code then code = short end
        end
    end
    if not code or titleFlat:find(TRIAL_ALIASES[code], 1, true) then return nil end
    local tag = (veteran and "v" or "n") .. zo_strupper(code)
    for word in zo_strlower(ev.title or ""):gmatch("%a+") do
        if word == zo_strlower(tag) then return nil end
    end
    return tag
end
Events.TrialTag = TrialTag

function Events:Values(state, name, open)
    local ev = state.ev
    local need = self:NeedText(state, open)
    local tag = TrialTag(ev)
    return {
        event = tag and string.format("%s (%s)", ev.title, tag) or ev.title, time = state.startTs and Relative(state.startTs) or Events.ChatTime(ev) or "now", date = Events.ChatTime(ev) or "", me = GetDisplayName(), name = name or "",
        need = need ~= "" and need or GetString(SI_FURYSGUILDTOOLSET_MORE_PEOPLE),
        cp = (ev.minCP or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CP_2), ev.minCP) or "",
        code = Invite:Code(),
    }
end

-- The tab ------------------------------------------------------------------------------------

function Events:RegisterTab()
    GT.Report:RegisterTab({
        id = "events",
        title = function() return self:TabTitle() end,
        tip = GetString(SI_FURYSGUILDTOOLSET_SIGN_UPS_FROM_A_SIGN_UP),
        GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)) end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_FILLS_YOUR_GUILD_EVENTS_FROM_DISCORD),
            GetString(SI_FURYSGUILDTOOLSET_FROM_HERE_YOU_CAN_INVITE_EVERYONE),
        },
        emptyText = "",   -- the top line already says how to paste a sheet
        GetSummary = function() return self:TabSummary() end,
        GetRows = function() return self:TabRows() end,
        columns = Events.columns,
        footer = function() return self:TabFooter() end,
        GetExportLines = function() return self:TabExportLines() end,
    })
    -- 2026.12.22.04 (Albert): the Calendar tab (Modules/Calendar.lua) sits right after Events.
    GT.Calendar:RegisterTab()
    -- 2026.12.13.10 (Albert, options A + C): Auto group has a tab of its own, right after Events,
    -- and follows Events' on / off. The weekly guild mail is on the Communications tab (Crier.lua).
    local function OffText() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)) end
    GT.Report:RegisterTab({
        id = "group",
        title = function() return self.sv.enabled and Invite:IsOn() and GetString(Invite:IsPaused() and SI_FURYSGUILDTOOLSET_AUTO_INVITE_FULL or SI_FURYSGUILDTOOLSET_AUTO_INVITE_ON) or GetString(SI_LIBFURY_AUTO_INVITE_2) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_INVITE_BY_CODE_ANYONE_WHO_TYPES),
        GetOffText = OffText,
        GetSummary = function() return self.sv.enabled and string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_BY_CODE_STATE), Invite:StateText()) or "" end,
        GetRows = function() return {} end,
        footer = function() return self:GroupFooter() end,
        GetExportLines = function() return { "Invite by code\t" .. Invite:StateText(), "Code\t" .. Invite:Code() } end,
        SetPanelShown = function(shown, area) return self:GroupPanelShown(shown, area) end,
    })
end

function Events:TabTitle()
    if not self.sv.enabled or not self.sv.event then return GetString(SI_FURYSGUILDTOOLSET_EVENTS_2) end
    local state = self:State()
    return #state.missing > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_EVENTS_3), #state.missing) or GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)
end

-- "8:45 PM", or "Wed 8:45 PM" when it isn't today.
local function Clock(ts)
    local text = GT.Theme.OsDate("%I:%M %p", ts):gsub("^0", "")
    if os.date("%Y%m%d", ts) ~= os.date("%Y%m%d", GetTimeStamp()) then text = GT.Theme.OsDate("%a ", ts) .. text end
    return text
end

function Events:TabSummary()
    if not self.sv.enabled then return "" end
    local state = self:State()
    if not state then
        return GetString(SI_FURYSGUILDTOOLSET_COPY_A_SIGN_UP_SHEET_IN)
    end
    local ev = state.ev
    local parts = {}
    local shown = {}
    for _, section in ipairs(ev.sections) do
        if section.kind ~= "out" then shown[#shown + 1] = section end
    end
    -- 1.25.0: a sheet with many roles (MT, OT, GH, KH, Plar...) is summed up per group role.
    if #shown > 6 then
        local KIND_NAME = { tank = GetString(SI_FURYSGUILDTOOLSET_TANKS_2), heal = GetString(SI_FURYSGUILDTOOLSET_HEALERS_2), dps = "DPS", any = GetString(SI_FURYSGUILDTOOLSET_OTHER_ROLES), standby = GetString(SI_FURYSGUILDTOOLSET_STANDBY) }
        local sums, order = {}, {}
        for _, section in ipairs(shown) do
            local key = section.wait and ("wait " .. section.wait) or section.kind
            local sum = sums[key]
            if not sum then
                local name = section.wait and string.format(GetString(SI_FURYSGUILDTOOLSET_ROLE_WAITLIST), KIND_NAME[section.wait] or section.waitFor) or KIND_NAME[section.kind] or section.name
                sum = { name = name, people = 0, max = nil, here = 0, kind = section.kind }
                sums[key] = sum
                order[#order + 1] = sum
            end
            sum.people = sum.people + #section.people
            if section.max then sum.max = (sum.max or 0) + section.max end
            sum.here = sum.here + state.here[section]
        end
        shown = {}
        for _, sum in ipairs(order) do
            shown[#shown + 1] = { name = sum.name, kind = sum.kind, max = sum.max, people = { n = sum.people }, here = sum.here }
        end
    end
    for _, section in ipairs(shown) do
        local count = section.people.n or #section.people
        local hereCount = section.here or state.here[section]
        local here = section.kind ~= "standby" and string.format(GetString(SI_FURYSGUILDTOOLSET_HERE), hereCount) or ""
        local name = section.flex and string.format(GetString(SI_FURYSGUILDTOOLSET_NAME_ANY_ROLE), section.name) or section.name
        parts[#parts + 1] = string.format("%s %d%s%s", name, count, section.max and ("/" .. section.max) or "", here)
    end
    local line = string.format("|c" .. GT.Theme.HEX.TEXT .. "%s|r%s.  %s.", ev.title, ev.time and (", " .. Events.ShowTime(ev.time)) or "", table.concat(parts, "; "))
    if (ev.minCP or 0) > 0 then line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_CP_3), ev.minCP) end
    local signup, now = self:NeedText(state, state.openSignup), self:NeedText(state, state.openNow)
    if next(state.openNow) == nil then
        -- No section has a limit (a class with Attendees only): no open slots to show.
    elseif state.mode == "now" then
        line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_NEED_NOW_WHO), now ~= "" and now or GetString(SI_FURYSGUILDTOOLSET_NOBODY))
        if signup ~= "" then line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_SLOTS_NOBODY_TOOK_WHAT), signup) end
    else
        line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_SIGN_UP_SLOTS_WHAT), signup ~= "" and signup or GetString(SI_FURYSGUILDTOOLSET_NONE))
        if state.formUpTs then
            line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_ADS_ASK_FOR_REPLACEMENTS_FROM), Clock(state.formUpTs))
        end
    end
    return line
end

local function CpText(info, minCP)
    if not info.cp then return "" end
    if minCP and minCP > 0 and info.cp < minCP then return "|c" .. GT.Theme.HEX.BAD .. info.cp .. "|r" end
    return tostring(info.cp)
end

-- The Rank column: the rank in a guild you advertise events in, else in the first of your
-- guilds they are in; and, when they are in several, every one of them for the row's tip.
function Events:RankText(account, index)
    local known = account and index[Norm(account)]
    if not known or #known.ranks == 0 then return "", nil end
    local pick = known.ranks[1]
    for _, r in ipairs(known.ranks) do
        if self.sv.adGuilds[r.guildId] then pick = r; break end
    end
    if #known.ranks == 1 then return pick.rank, nil end
    local all = {}
    for _, r in ipairs(known.ranks) do all[#all + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_IN_GUILD), r.rank, U.GuildName(r.guildId)) end
    return pick.rank, string.format(GetString(SI_FURYSGUILDTOOLSET_RANKS_LIST_PERIOD), table.concat(all, ", "))
end

function Events:TabRows()
    if not self.sv.enabled then return {} end
    local state = self:State()
    if not state then return {} end
    local rows = {}
    local minCP = state.ev.minCP
    for _, info in ipairs(state.entries) do
        local person = info.person
        local accountText = info.account or "|c" .. GT.Theme.HEX.SUB .. "?|r"
        local tip
        if info.how == "name" then
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_WAS_MATCHED_TO_BY_NAME_RIGHT), person.raw, info.account)
        elseif info.how == "guess" then
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_WAS_MATCHED_TO_THE_ONLY_ACCOUNT), person.raw, info.account)
        elseif info.how == "picked" then
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_MATCHED_TO), person.raw, info.account)
        end
        if (minCP or 0) > 0 and info.cp and info.cp < minCP then
            tip = (tip and (tip .. "\n") or "") .. string.format(GetString(SI_FURYSGUILDTOOLSET_UNDER_THE_CP_REQUIREMENT), minCP)
        end
        local rank, rankTip = self:RankText(info.account, state.index)
        if rankTip then tip = (tip and (tip .. "\n") or "") .. rankTip end
        if info.section.waitFor then
            tip = (tip and (tip .. "\n") or "") .. string.format(GetString(SI_FURYSGUILDTOOLSET_ON_THE_WAITLIST_NEXT_IN_LINE), info.section.waitFor, info.section.waitFor)
        elseif info.section.flex then
            tip = (tip and (tip .. "\n") or "") .. GetString(SI_FURYSGUILDTOOLSET_STANDBY_CAN_PLAY_ANY_ROLE_AND)
        end
        local row = {
            cells = { info.section.name, person.raw, accountText, rank, info.statusText, info.groupRole and (ROLE_NAME[info.groupRole] or "-") or "", CpText(info, minCP) },
            tooltip = tip,
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, self:MenuItems(info, state))
    end
    for _, info in ipairs(state.walkIns) do
        local rank, rankTip = self:RankText(info.account, state.index)
        local row = {
            cells = { GetString(SI_FURYSGUILDTOOLSET_NOT_SIGNED_UP), "", info.account, rank, GetString(SI_FURYSGUILDTOOLSET_IN_GROUP), ROLE_NAME[info.groupRole] or "-", CpText(info, minCP) },
            tooltip = GetString(SI_FURYSGUILDTOOLSET_IN_YOUR_GROUP_BUT_NOT_ON) .. (rankTip and ("\n" .. rankTip) or ""),
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, GT.Report.ContactItems(info.account))
    end
    return rows
end

function Events:MenuItems(info, state)
    local items = {}
    local account = info.account
    local values = self:Values(state, info.person.base)
    if account and account ~= GetDisplayName() then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), account), fn = function() A.Warn(account, "", Fill(self.sv.whisperText, values), "whisper") end }
        if not info.inGroup then
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_NAME_TO_THE_GROUP), account), fn = function() self:Invite(account) end }
        end
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), account), fn = function() A.Warn(account, Fill(self.sv.mailSubject, values), Fill(self.sv.mailText, values), "mail") end }
    end
    if account then items[#items + 1] = GT.Report.CopyItem(account) end
    -- 2026.12.19.08 (Albert): the Members tab's other items (friend, travel, raffle tickets...).
    if account and account ~= GetDisplayName() then
        items[#items + 1] = { inPlace = true, expand = function() return GT.modules.members:EventItems(account) end }
    end
    if info.person.base ~= "" and info.person.base ~= account then items[#items + 1] = GT.Report.CopyItem(info.person.base) end
    if info.how ~= "picked" and not info.person.account then
        -- 2026.12.13.05 (release checks: searching every member for each unmatched name on every
        -- draw cost 50-100 ms each time the Events tab drew): the suggestions are worked out only
        -- when the right-click menu opens. The menu shows the same lines as before.
        items[#items + 1] = { inPlace = true, expand = function()
            local found = {}
            for _, name in ipairs(self:Suggestions(info.person, state.index)) do
                if name ~= account then
                    found[#found + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SET_ACCOUNT) .. name, fn = function() self:SetAccount(info.person, name) end }
                end
            end
            return found
        end }
    end
    items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SET_ACCOUNT_TYPE_IT), tip = GetString(SI_FURYSGUILDTOOLSET_TYPE_THEIR_ACCOUNT_IT_S_CHECKED), fn = function() self:AskAccount(info.person, account) end }
    if info.how == "picked" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_FORGET_THE_ACCOUNT_FOR) .. info.person.base, fn = function() self:SetAccount(info.person, "") end }
    end
    -- 1.34.24 (Albert): Kick and Kick and blacklist, worked out when the menu opens.
    if account and account ~= GetDisplayName() then
        -- 1.34.52 (Albert): Set rank, for each guild where you may change their rank.
        -- 2026.12.19.08 (Albert): Promote, Demote, Edit note and the rest, as on the Members tab.
        items[#items + 1] = { expand = function() return GT.modules.members:EventGuildItems(account) end }
        items[#items + 1] = { expand = function() return GT.Report.RankItems(account) end }
        items[#items + 1] = { expand = function() return GT.Report.RemoveItems(account) end }
    end
    return items
end

function Events:TabFooter()
    if not self.sv.enabled then return {} end
    -- 2026.12.13.10 (Albert: the buttons can be consolidated): Advertise, Copy for Discord and
    -- Group Finder are one Find people menu.
    return {
        { label = GetString(SI_FURYSGUILDTOOLSET_PASTE_SIGN_UPS), width = 150, main = true, tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_BOX_TO_PASTE_A), fn = function() self:AskPaste() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_INVITE_ONLINE), width = 140, tip = GetString(SI_FURYSGUILDTOOLSET_SENDS_A_GROUP_INVITE_TO_EVERY), fn = function() self:InviteOnline() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_FIND_PEOPLE), width = 150, menu = true,
          tip = GetString(SI_FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS_PUTS_AN_AD),
          fn = function(control) self:FindPeopleMenu(control) end },
        -- 2026.12.19.03 (Albert): Copy for ESO Logs is its own button, not in Find people.
        { label = GetString(SI_FURYSGUILDTOOLSET_COPY_FOR_ESO_LOGS), width = 170,
          tip = GetString(SI_FURYSGUILDTOOLSET_THE_LINE_FOR_THE_ESO_LOGS),
          fn = function() self:CopyForEsoLogs() end },
        -- 2026-12-17 (Albert: "clunky to move between them"): Auto invite on/off from here too,
        -- the same switch as the Auto invite tab's Turn on / Turn off.
        { label = Invite:IsOn() and (GetString(SI_FURYSGUILDTOOLSET_TURN_OFF_AUTO_INVITE)) or GetString(SI_FURYSGUILDTOOLSET_TURN_ON_AUTO_INVITE), width = 190,
          tip = GetString(SI_FURYSGUILDTOOLSET_TURNS_AUTO_INVITE_ON_AS_FILL),
          -- 2026.12.19.05 (Albert): from the Events tab it fills the event's group, so Fill to
          -- switches to The event's group (it kept the last pick from the Auto invite tab, a Group
          -- of 4, and stopped at 4). With no event pasted it goes as Fill to says.
          fn = function()
              if Invite:IsOn() then Invite:TurnOff() return end
              if Invite:Event() then Invite:SetFill("event") end
              Invite:TurnOn()
          end },
        { label = GetString(SI_LIBFURY_W_CLEAR), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_EVENT_SHOWN_NOW_FOR), fn = function() self:ClearEvent() end },
    }
end

function Events:TabExportLines()
    local lines = { "Signed up as\tDiscord name\tAccount\tRank\tStatus\tGroup role\tCP" }
    local state = self.sv.enabled and self:State()
    if not state then return lines end
    local function Plain(text) return (tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")) end
    for _, info in ipairs(state.entries) do
        lines[#lines + 1] = table.concat({ info.section.name, info.person.raw, info.account or "", (self:RankText(info.account, state.index)), Plain(info.statusText),
            info.groupRole and (ROLE_NAME[info.groupRole] or "") or "", info.cp and tostring(info.cp) or "" }, "\t")
    end
    for _, info in ipairs(state.walkIns) do
        lines[#lines + 1] = table.concat({ "Not signed up", "", info.account, (self:RankText(info.account, state.index)), "In group", ROLE_NAME[info.groupRole] or "", info.cp and tostring(info.cp) or "" }, "\t")
    end
    return lines
end

-- The text window --------------------------------------------------------------------------
-- One window for pasting the post, typing an account and checking the Group Finder listing.

-- def.singleLine: a one-line box (Set account) in a short window instead of the big text box.
-- def.onShown runs a moment after the window opens (after the right-click menu has closed).
local INPUT_HEIGHT, INPUT_HEIGHT_LINE = 520, 230
local INPUT_HINT_TOP, INPUT_LINE_ROOM = 58, 120   -- hint starts 58 below the top; box + buttons need 120 under it

local function InputBox(def)
    if def and def.singleLine then return FurysGuildToolset_EventsInputLineBox end
    return FurysGuildToolset_EventsInputTextBox
end

function Events:OpenInput(def)
    self.input = def
    FurysGuildToolset_EventsInputTitle:SetText(def.title)
    FurysGuildToolset_EventsInputHint:SetText(def.hint or "")
    FurysGuildToolset_EventsInputOK:SetText(def.okLabel or "OK")
    FurysGuildToolset_EventsInputText:SetHidden(def.singleLine == true)
    FurysGuildToolset_EventsInputLine:SetHidden(def.singleLine ~= true)
    self:FitInput()
    FurysGuildToolset_EventsInputTemplate:SetHidden(def.tools ~= true)
    FurysGuildToolset_EventsInputTime:SetHidden(def.tools ~= true)
    self.inputPick:SetHidden(def.pick == nil)
    FurysGuildToolset_EventsInputLineBox:SetDefaultText(def.defaultText or "@account")
    local box = InputBox(def)
    box:SetText(def.text or "")
    U.ShowOnTop(FurysGuildToolset_EventsInput)
    box:TakeFocus()
    if def.onShown then
        zo_callLater(function() if self.input == def and not FurysGuildToolset_EventsInput:IsHidden() then def.onShown() end end, 100)
    end
end

-- 2026.12.09.07 (Albert): the account window's hint wrapped to a third line that ran into the
-- box. The box now sits above the buttons and the window grows with the hint's lines.
function Events:FitInput()
    local def = self.input
    if not (def and def.singleLine) then
        FurysGuildToolset_EventsInput:SetHeight(INPUT_HEIGHT)
        return
    end
    local hintHeight = FurysGuildToolset_EventsInputHint:GetTextHeight()
    FurysGuildToolset_EventsInput:SetHeight(math.max(INPUT_HEIGHT_LINE, math.ceil(INPUT_HINT_TOP + hintHeight + INPUT_LINE_ROOM)))
end

function Events:CloseInput()
    FurysGuildToolset_EventsInputTextBox:LoseFocus()
    FurysGuildToolset_EventsInputLineBox:LoseFocus()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_EventsInput)
end

-- onOk returning false keeps the window open (Set account shows why the name wasn't found).
function Events:SubmitInput()
    local def = self.input
    local text = InputBox(def):GetText() or ""
    if def and def.onOk(text) == false then return end
    if self.input == def then self:CloseInput() end
end

function Events:InputTip()
    return self.input and self.input.okTip or ""
end

function Events:AskPaste()
    self:OpenInput({
        title = GetString(SI_FURYSGUILDTOOLSET_PASTE_SIGN_UPS),
        hint = GetString(SI_FURYSGUILDTOOLSET_IN_DISCORD_SELECT_THE_SIGN_UP),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_READ_SIGN_UPS),
        okTip = GetString(SI_FURYSGUILDTOOLSET_READS_THE_SHEET_AND_SHOWS_EACH),
        onOk = function(text) self:ReadPaste(text) end,
        tools = true,
    })
end

function Events:ReadPaste(text)
    local ev, reason = Events.Parse(text)
    if not ev then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_THAT_POST), reason)
        return
    end
    self.sv.event = ev
    self.cache = nil
    local people = 0
    for _, section in ipairs(ev.sections) do people = people + #section.people end
    local readIn = people == 1 and (#ev.sections == 1 and SI_FURYSGUILDTOOLSET_READ_IN_1_SIGN_UP_1_ROLE or SI_FURYSGUILDTOOLSET_READ_IN_1_SIGN_UP_N_ROLES)
        or (#ev.sections == 1 and SI_FURYSGUILDTOOLSET_READ_IN_N_SIGN_UPS_1_ROLE or SI_FURYSGUILDTOOLSET_READ_IN_N_SIGN_UPS_N_ROLES)
    U.Print(GetString(readIn), ev.title, people, #ev.sections, (ev.minCP or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CP_4), ev.minCP) or "")
    local start = Events.StartTime(ev.time)
    if start then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_STARTS_YOUR_TIME), GT.Theme.OsDate("%a %b %d, %I:%M %p", start):gsub(" 0", " "))
    elseif ev.time then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_THE_TIME_WRITE), ev.time)
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_TIME_ON_THE_SHEET_SO))
    end
    local state = self:State()
    if state then
        local matched = 0
        for _, info in ipairs(state.entries) do
            if info.account and info.status then matched = matched + 1 end
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_OF_SIGN_UPS_MATCHED_TO_AN), matched, #state.entries)
    end
    GT.Report:Show("events")
end

-- Blank sign-up sheets to post in Discord (1.25.0, Albert). Line 1 is the title, tags have a
-- colon, roles are "Name (have / need)" with names under them. 1.25.4 (Albert): several
-- examples, one per page of the copy window, to pick from.
local TEMPLATE_NAMES = { GetString(SI_FURYSGUILDTOOLSET_TRIAL_WITH_YOUR_OWN_ROLES), GetString(SI_FURYSGUILDTOOLSET_TRIAL), GetString(SI_FURYSGUILDTOOLSET_DUNGEON_OR_GROUP_OF_4), GetString(SI_FURYSGUILDTOOLSET_CLASS_OR_EVENT_WITH_NO_ROLES) }

function Events:TemplateTexts()
    local now = GetTimeStamp()
    -- The example time: next Saturday, 8 PM, in your own time zone.
    local days = (6 - tonumber(os.date("%w", now))) % 7
    if days == 0 then days = 7 end
    local when = "Time: " .. os.date("%a %b %d", now + days * 86400):gsub(" 0", " ") .. " 8:00 PM " .. Events.YourZoneName(now)
    return {
        table.concat({
            "Trial name", "A line or two about the run: what it is, what to bring.", when, "CP: 160",
            -- 1.25.2 (Albert): example roles, any name before (have / need) works.
            "MT (0 / 1)", "OT (0 / 1)", "GH (0 / 1)", "KH (0 / 1)", "DPS (0 / 7)", "Portal (0 / 1)",
            "Standby", "Tentative", "Absent",
        }, "\n"),
        table.concat({
            "Trial name", "A line or two about the run: what it is, what to bring.", when, "CP: 160",
            "Tank (0 / 2)", "Healer (0 / 2)", "DPS (0 / 8)",
            "Standby", "Tentative", "Absent",
        }, "\n"),
        table.concat({
            "Dungeon name", "A line about the run: vet or normal, hard mode, what to bring.", when, "CP: 160",
            "Tank (0 / 1)", "Healer (0 / 1)", "DPS (0 / 2)",
            "Standby", "Tentative", "Absent",
        }, "\n"),
        table.concat({
            "Class name", "A line about the class or event: what it's about, where to meet.", when,
            "Attending (0 / 20)",
            "Tentative", "Absent",
        }, "\n"),
    }
end

function Events:TemplateText(n)
    return self:TemplateTexts()[n or 1]
end

-- Page 1 of the copy window (1.25.9, Albert): how a sheet is read. The examples follow.
local TEMPLATE_HELP = table.concat({
    GetString(SI_FURYSGUILDTOOLSET_HOW_A_SIGN_UP_SHEET_IS),
    GetString(SI_FURYSGUILDTOOLSET_CLICK_NEXT_PART_FOR_THE_EXAMPLES),
    "",
    GetString(SI_FURYSGUILDTOOLSET_LINE_1_IS_ALWAYS_THE_TITLE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_LINES_UNDER_THE_TITLE_BEFORE_THE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_TAGS_HAVE_A_COLON_AND_CAN),
    "  Time: Sat Nov 28 8:00 PM CT   (write the time zone: CT, ET, PT, CET, UTC+2 and others. Also 2026-11-28 20:00 CT, 28.11.2026 20:00 CET or a Discord time code from the Discord time button)",
    "  CP: 600",
    "  Duration: 2 hours",
    "",
    GetString(SI_FURYSGUILDTOOLSET_ROLES_ARE_A_NAME_WITH_HAVE),
    "  MT (1 / 1)",
    "  @Furyous",
    GetString(SI_FURYSGUILDTOOLSET_ANY_NAME_WORKS_AS_A_ROLE),
    GetString(SI_FURYSGUILDTOOLSET_NAMES_NAME_OR_NAME_ACCOUNT_WHEN),
    "",
    GetString(SI_FURYSGUILDTOOLSET_ATTENDING_0_20_IS_FOR_CLASSES),
    "",
    GetString(SI_FURYSGUILDTOOLSET_STANDBY_TENTATIVE_AND_ABSENT_ARE_NEVER),
    "",
    GetString(SI_FURYSGUILDTOOLSET_WAITLISTED_3_RIGHT_UNDER_A_ROLE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_MIX_AND_MATCH_THE_EXAMPLES_ARE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_LINES_THE_ADDON_DOESN_T_KNOW),
}, "\n")

function Events:CopyTemplate()
    local Report = GT.Report
    Report.exportParts = { TEMPLATE_HELP }
    Report.exportTitles = { GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_SHEETS_HOW_THEY_RE) }
    for i, text in ipairs(self:TemplateTexts()) do
        Report.exportParts[#Report.exportParts + 1] = text
        Report.exportTitles[#Report.exportTitles + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_EXAMPLE_OF), i, #TEMPLATE_NAMES, TEMPLATE_NAMES[i])
    end
    Report.exportTitle = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_SHEET_EXAMPLES)
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_PAGE_1_EXPLAINS_THE_LAYOUT_NEXT)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_HOW_SIGN_UP_SHEETS_WORK_IS), #TEMPLATE_NAMES, table.concat(TEMPLATE_NAMES, "; "))
end

-- Discord time codes (1.25.0, Albert): a date and time becomes <t:...> codes that Discord shows
-- in each reader's own time zone.
function Events:AskDiscordTime()
    local ev = self.sv.event
    self:OpenInput({
        title = GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME),
        hint = GetString(SI_FURYSGUILDTOOLSET_PICK_THE_DAY_AND_TIME_ON),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_MAKE_TIME_CODE),
        okTip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_DISCORD_TIME_CODES_TO_COPY),
        singleLine = true,
        defaultText = "Sat Nov 28 8:00 PM CT",
        text = ev and ev.time or "",
        onOk = function(text) return self:ShowDiscordTime(text) end,
        pick = function() self:PickDiscordTime() end,
    })
end

-- 1.34.50 (Albert): the Discord time window has a calendar. It opens on the time typed in the
-- box when that can be read, else on the next quarter hour. The pick is written into the box as
-- "2026-12-02 20:00" (no time zone: your own time), so typing still works as before.
function Events:PickDiscordTime()
    local box = FurysGuildToolset_EventsInputLineBox
    local typed = Events.StartTime(box:GetText() or "")
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME),
        what = GetString(SI_FURYSGUILDTOOLSET_TIME),
        value = typed or (math.ceil(GetTimeStamp() / 900) * 900),
        okText = GetString(SI_FURYSGUILDTOOLSET_USE_THIS_TIME),
        okTip = GetString(SI_FURYSGUILDTOOLSET_WRITES_THIS_DATE_AND_TIME_YOUR),
        onPick = function(ts)
            if FurysGuildToolset_EventsInput:IsHidden() then return end
            box:SetText(os.date("%Y-%m-%d %H:%M", ts))
            box:TakeFocus()
        end,
    })
end

function Events:ShowDiscordTime(text)
    local ts, zone = Events.StartTime(text)
    if not ts then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_AS_A_DATE), Trim(text))
        return false
    end
    local yours = os.date("%a %b %d, %Y %I:%M %p", ts):gsub(" 0", " ")
    local Report = GT.Report
    Report.exportParts = { table.concat({
        string.format("Time: <t:%d:F> (<t:%d:R>)", ts, ts),
        "",
        string.format(GetString(SI_FURYSGUILDTOOLSET_DATE_AND_TIME_T_F), ts),
        string.format(GetString(SI_FURYSGUILDTOOLSET_SHORT_T_F), ts),
        string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTDOWN_T_R), ts),
        string.format(GetString(SI_FURYSGUILDTOOLSET_TIME_ONLY_T_T), ts),
    }, "\n") }
    Report.exportTitle = GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME)
    Report.exportTitles = nil
    Report.exportHint = string.format(GetString(SI_FURYSGUILDTOOLSET_READ_AS_COPY_THE_LINE_YOU), yours,
        zone and zone ~= "Discord" and string.format(GetString(SI_FURYSGUILDTOOLSET_WRITTEN_IN_ZONE), zone) or GetString(SI_FURYSGUILDTOOLSET_YOUR_TIME_2))
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME_FOR_YOUR_TIME_IS), yours)
end

-- Clears the pasted event (1.15.0). The Discord name to @account matches stay.
function Events:ClearEvent()
    local ev = self.sv.event
    if not ev then U.Print(GetString(SI_FURYSGUILDTOOLSET_THERE_S_NO_EVENT_TO_CLEAR)); return end
    self.sv.event = nil
    self.cache = nil
    self.adQueue = nil
    EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CLEARED_YOUR_MATCHED_ACCOUNTS_ARE_KEPT), ev.title)
    GT.Report:RefreshIfShown()
end

-- Looks a typed @account up in everything the game lets an addon see: the members of all your
-- guilds, your friend list, your group and the game's recent contacts (1.21.0, recent 1.22.0).
-- There's no call that asks the server whether any account exists, so other names can't be
-- checked. Returns the entry from AccountCandidates, or nil and up to four close names.
function Events:LookupAccount(account)
    local list = self.accountList or self:AccountCandidates()
    local found = list[zo_strlower(account)]
    if found then return found end
    local close = {}
    for _, entry in ipairs(self:AccountMatches(account)) do
        if #close < 4 then close[#close + 1] = entry.name end
    end
    return nil, close
end

-- Suggestions as you type (1.22.0) -----------------------------------------------------------
-- The game's own autocomplete (ZO_AutoComplete, the one under the mail "To" box), fed with
-- @accounts only: members of all your guilds, your friends, your group, and the game's list
-- of people you recently mailed, whispered or met (AUTO_COMPLETE_FLAG_RECENT). Each line shows
-- where the name comes from. Up, Down and Tab or a click pick one; Enter saves.

local MAX_SUGGESTIONS = 8

-- [lower @name] = { name, places = { "nUber", ... }, online }
function Events:AccountCandidates()
    local list = {}
    local function Add(name, place, online)
        if not name or name == "" or name:sub(1, 1) ~= "@" then return end
        local key = zo_strlower(name)
        local entry = list[key]
        if not entry then
            entry = { name = name, norm = Norm(name), places = {}, online = false }
            list[key] = entry
        end
        if place and not entry.places[place] then
            entry.places[place] = true
            entry.places[#entry.places + 1] = place
        end
        if online then entry.online = true end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        local guildName = U.GuildName(guildId)
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            Add(name, guildName, status ~= PLAYER_STATUS_OFFLINE)
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status = GetFriendInfo(i)
        Add(name, "friend", status ~= PLAYER_STATUS_OFFLINE)
    end
    for _, member in pairs(self:BuildGroup()) do
        Add(member.name, "group", member.online)
    end
    local recent = {}
    ZO_AutoComplete.FlagHandlers[AUTO_COMPLETE_FLAG_RECENT](recent, "", false, true)
    for _, name in pairs(recent) do Add(name, nil, false) end
    list[zo_strlower(GetDisplayName())] = nil
    return list
end

local function SuggestionLabel(entry)
    local where = #entry.places > 0 and table.concat(entry.places, ", ") or GetString(SI_FURYSGUILDTOOLSET_RECENT_CONTACT)
    local label = string.format("%s  |c" .. GT.Theme.HEX.MUTED .. "%s|r", entry.name, where)
    if entry.online then label = label .. GetString(SI_FURYSGUILDTOOLSET_ONLINE) end
    return label
end

-- The best names for what's typed: names starting with it, then containing it, then the same
-- letters ignoring dots, dashes and fancy letters, then the game's fuzzy match. With nothing
-- typed yet: names that look like the Discord name.
function Events:AccountMatches(text, person)
    local list = self.accountList or {}
    local typed = zo_strlower(Trim(text or "")):gsub("^@", "")
    local found, seen = {}, {}
    local function Take(entry)
        if entry and #found < MAX_SUGGESTIONS and not seen[entry.name] then
            seen[entry.name] = true
            found[#found + 1] = entry
        end
    end
    local function Pass(test)
        local hits = {}
        for key, entry in pairs(list) do
            if not seen[entry.name] and test(key:sub(2), entry) then hits[#hits + 1] = entry end
        end
        table.sort(hits, function(a, b)
            if a.online ~= b.online then return a.online end
            return zo_strlower(a.name) < zo_strlower(b.name)
        end)
        for _, entry in ipairs(hits) do Take(entry) end
    end
    if typed == "" then
        if not person then return found end
        local keys = { person.key }
        if person.nick then keys[#keys + 1] = Norm(person.nick) end
        for _, alt in ipairs(person.alts or {}) do keys[#keys + 1] = alt end
        for _, key in ipairs(keys) do
            if #key >= 3 then
                Pass(function(_, entry) local n = entry.norm return n:find(key, 1, true) ~= nil or (#n >= 4 and key:find(n, 1, true) ~= nil) end)
            end
        end
    else
        local plain = Norm(typed)
        Pass(function(name) return name:sub(1, #typed) == typed end)
        Pass(function(name) return name:find(typed, 1, true) ~= nil end)
        if #plain >= 2 then Pass(function(_, entry) return entry.norm:find(plain, 1, true) ~= nil end) end
        if #found < MAX_SUGGESTIONS and #typed >= 3 then
            local byLower = {}
            for key in pairs(list) do byLower[key] = key end
            for _, key in ipairs(GetTopMatchesByLevenshteinSubStringScore(byLower, "@" .. typed, 1, MAX_SUGGESTIONS) or {}) do Take(list[key]) end
        end
    end
    return found
end

-- Puts the matches in the drop-down under the box (the game's own list under a text box).
function Events:ShowAccountSuggestions(text)
    local complete = self.accountComplete
    local def = self.input
    if not complete or not def or not def.person then return end
    local labels = {}
    self.accountLabels = {}
    for _, entry in ipairs(self:AccountMatches(text, def.person)) do
        local label = SuggestionLabel(entry)
        self.accountLabels[label] = entry.name
        labels[#labels + 1] = label
    end
    if not complete:ApplyAutoCompletionResults(unpack(labels)) then complete:Hide() end
end

function Events:SetUpAccountComplete()
    if self.accountComplete then return end
    local box = FurysGuildToolset_EventsInputLineBox
    local complete = ZO_AutoComplete:New(box, nil, nil, AUTO_COMPLETION_ONLINE_OR_OFFLINE, MAX_SUGGESTIONS, AUTO_COMPLETION_MANUAL_MODE)
    complete:SetUseCallbacks(true)
    complete:RegisterCallback(ZO_AutoComplete.ON_ENTRY_SELECTED, function(label)
        local name = self.accountLabels and self.accountLabels[label]
        if name then
            -- Setting the text would show the list again; this pick is done.
            self.accountPicking = true
            box:SetText(name)
            box:SetCursorPosition(#name)
            self.accountPicking = false
        end
    end)
    ZO_PreHookHandler(box, "OnTextChanged", function()
        if not self.accountPicking and self.input and self.input.person and box:HasFocus() then self:ShowAccountSuggestions(box:GetText()) end
    end)
    self.accountComplete = complete
end

function Events:AskAccount(person, current)
    self:SetUpAccountComplete()
    self.accountList = self:AccountCandidates()
    local def
    def = {
        title = string.format(GetString(SI_FURYSGUILDTOOLSET_ACCOUNT_FOR_NAME), person.base),
        hint = string.format(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_ESO_ACCOUNT_OF_NAMES), person.raw),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_SAVE_ACCOUNT),
        okTip = GetString(SI_FURYSGUILDTOOLSET_CHECKS_THE_ACCOUNT_AND_REMEMBERS_IT),
        text = current or "@",
        singleLine = true,
        person = person,
        onOk = function(text) return self:CheckAccount(person, text, def) end,
        onShown = function() self:ShowAccountSuggestions(FurysGuildToolset_EventsInputLineBox:GetText()) end,
    }
    self:OpenInput(def)
end

-- Saves a typed account once it's found in your guilds, friends or group, with the game's
-- spelling. Not found: the window stays open and says so, with close names; pressing
-- "Save anyway" on the same name keeps it.
function Events:CheckAccount(person, text, def)
    local account = U.NormalizeName(Trim((text:gsub("[\r\n].*", ""))))
    if account == "" or account == "@" then
        self:SetAccount(person, "")
        return true
    end
    local found, close = self:LookupAccount(account)
    if found then
        local note = GetString(SI_FURYSGUILDTOOLSET_CHECKED_A_RECENT_CONTACT)
        if #found.places > 0 then
            note = string.format(GetString(SI_FURYSGUILDTOOLSET_CHECKED_IN), table.concat(found.places, ", "), found.online and (GetString(SI_FURYSGUILDTOOLSET_ONLINE_2)) or GetString(SI_FURYSGUILDTOOLSET_OFFLINE_2))
        end
        self:SetAccount(person, found.name, note)
        return true
    end
    if def.unchecked == zo_strlower(account) then
        self:SetAccount(person, account, GetString(SI_FURYSGUILDTOOLSET_NOT_CHECKED_NOT_IN_YOUR_GUILDS))
        return true
    end
    def.unchecked = zo_strlower(account)
    local hint = string.format(GetString(SI_FURYSGUILDTOOLSET_ISN_T_IN_ANY_OF_YOUR), account)
    if #close > 0 then hint = hint .. string.format(GetString(SI_FURYSGUILDTOOLSET_DID_YOU_MEAN_ACCOUNTS), table.concat(close, ", ")) end
    hint = hint .. GetString(SI_FURYSGUILDTOOLSET_FIX_THE_NAME_OR_PRESS_SAVE)
    FurysGuildToolset_EventsInputHint:SetText(hint)
    self:FitInput()
    FurysGuildToolset_EventsInputOK:SetText(GetString(SI_FURYSGUILDTOOLSET_SAVE_ANYWAY))
    def.okTip = GetString(SI_FURYSGUILDTOOLSET_KEEPS_THIS_ACCOUNT_AS_TYPED_WITHOUT)
    return false
end

-- Actions ---------------------------------------------------------------------------------

local function CanInvite()
    if IsUnitSoloOrGroupLeader("player") then return true end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ONLY_THE_GROUP_LEADER_CAN_INVITE))
    return false
end

function Events:Invite(account)
    if not CanInvite() then return end
    GroupInviteByName(account)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_GROUP_INVITE_SENT_TO), account)
end

function Events:InviteOnline()
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    if not CanInvite() then return end
    -- 2026.12.13.03 (Albert: 6 people got invites he didn't mean to send): asks first, naming
    -- everyone, so a stray click on this button sends nothing.
    local sent = {}
    for _, info in ipairs(state.missing) do
        if info.account and info.status and info.status ~= PLAYER_STATUS_OFFLINE and info.account ~= GetDisplayName() then
            sent[#sent + 1] = info.account
        end
    end
    if #sent == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_WHO_SIGNED_UP_IS_ONLINE))
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SEND_GROUP_INVITES), string.format(GetString(#sent == 1 and SI_FURYSGUILDTOOLSET_SEND_A_GROUP_INVITE_TO_1_SIGN_UP or SI_FURYSGUILDTOOLSET_SEND_A_GROUP_INVITE_TO_N_SIGN_UPS), #sent,
        state.ev.title or GetString(SI_FURYSGUILDTOOLSET_THE_PASTED_SHEET), table.concat(sent, ", ")), GetString(SI_FURYSGUILDTOOLSET_INVITE_2), function()
        if not CanInvite() then return end
        for _, account in ipairs(sent) do GroupInviteByName(account) end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_GROUP_INVITES_SENT_TO), table.concat(sent, ", "))
    end)
end

-- When the code invites (1.23.1; it used to need a pasted event, so with none it silently did
-- nothing):
--   No event pasted, or the pasted one started more than CODE_HOURS_AFTER_START ago: anyone who
--   types the code, up to a full group. Returns "open".
--   An event pasted: the event's group size and CP. Returns "event", state.
-- 1.34.6 (Albert): this used to wait until the group formed (start time minus the forming
-- minutes) and invite nobody before that. Now turning it on invites right away, before the
-- form time too. "Forms" only switches the ads from sign-ups to replacements; nothing in the
-- game happens at that time, so nothing else changes.
function Events:CodeWindow()
    local state = self:State()
    if not state then return "open" end
    if state.startTs and GetTimeStamp() > state.startTs + CODE_HOURS_AFTER_START * 3600 then return "open" end
    return "event", state
end

-- The group size the event needs: its role limits (Standby left out), or a full group.
local function GroupLimit(ev)
    local total = 0
    for _, section in ipairs(ev.sections) do
        if section.max and (ROLE_OF_KIND[section.kind] or section.kind == "any") then total = total + section.max end
    end
    return (total > 0 and total < MAX_GROUP) and total or MAX_GROUP
end

-- Auto invite ----------------------------------------------------------------------------------

-- 2026.12.13.21 (Albert): Auto invite (invite by code) moved to LibFury, so Fury's Quality of Life
-- can show it too. This tab shows LibFury's panel; the Toolset adds the pasted event (its size and
-- CP), its chat lines and the settings it had before (handed over once, the first time).
function Events:InitInvite()
    local sv = self.sv
    Invite:Seed({ code = sv.inviteCode, fill = sv.codeFill, kick = sv.kickOffline, minutes = sv.kickOfflineMinutes, guilds = sv.adGuilds })
    Invite:AddHost({
        name = "Guild Toolset",
        active = function() return self.sv.enabled == true end,
        chat = function(text, kind) U.Tell("events", kind, "%s", text) end,
        open = function() GT.Report:Show("group") end,
    })
    Invite:SetEventSource(function()
        if not self.sv.enabled then return nil end
        local kind, state = self:CodeWindow()
        if kind ~= "event" then return nil end
        return { title = state.ev.title, size = GroupLimit(state.ev), minCP = state.ev.minCP or 0 }
    end)
    Invite:OnChange(function() GT.Report:RefreshIfShown() end)
end

-- Anything that opened the old Invite by code window: the Auto invite tab.
function Events:ToggleCodeWindow()
    GT.Report:Show("group")
end

-- Called by the report window: the Auto invite tab shows its page instead of a list.
function Events:GroupPanelShown(shown, area)
    if not shown or not self.sv.enabled then
        if self.codeUI then self.codeUI.root:SetHidden(true) end
        return false
    end
    self.codeUI = self.codeUI or Invite:Panel(GT.Theme, area:GetParent(), "FurysGuildToolset_EventsGroupPanel", { wide = true })
    local root = self.codeUI.root
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    root:SetHidden(false)
    self.codeUI:Update()
    return true
end

function Events:GroupFooter()
    if not self.sv.enabled then return {} end
    return {
        { label = Invite:IsOn() and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON), width = 130, main = true,
          tip = GetString(SI_FURYSGUILDTOOLSET_TURNS_AUTO_INVITE_ON_AS_FILL_2),
          fn = function() Invite:Toggle() end },
        -- 2026.12.18.02: Copy code ad moved into the panel's Code ad row (as "Copy").
    }
end


-- The ad without the invite code, for when Invite by code is off (1.13.2). The words from the
-- one before {code} up to "or" go: "Type {code} into guild chat or whisper {me}." becomes
-- "Whisper {me}.", "Need {need}, type {code} or whisper {me}!" becomes "Need {need}, whisper
-- {me}!". With no "or" after it, the sentence (or its part after the last comma) goes.
local function WithoutCode(template)
    if not template:find("{code}", 1, true) then return template end
    local out = {}
    for sentence, stop in template:gmatch("([^%.!%?]+)([%.!%?]*)") do
        local at = sentence:find("{code}", 1, true)
        if not at then
            out[#out + 1] = sentence .. stop
        else
            local before = sentence:sub(1, at - 1)
            local wordStart = before:match("()%S+%s*$") or at
            local _, orEnd = sentence:find("%sor%s+", at)
            if orEnd then
                local head, tail = sentence:sub(1, wordStart - 1), sentence:sub(orEnd + 1)
                if not head:find("%S") then tail = zo_strupper(tail:sub(1, 1)) .. tail:sub(2) end
                out[#out + 1] = head .. tail .. stop
            else
                local comma = before:match(".*(),")
                if comma then out[#out + 1] = sentence:sub(1, comma - 1) .. stop end
            end
        end
    end
    return table.concat(out)
end

-- Asks which kind of ad: sign-ups for the slots nobody has taken (before the group forms) or
-- replacements for what the group is missing now. The one that fits the time comes first.
-- The ad / Discord choices: sign-ups or join now (the one that fits first), plus Ping missing.
function Events:AdItems(state, missing)
    local signup, now = self:NeedText(state, state.openSignup), self:NeedText(state, state.openNow)
    local items
    if next(state.openNow) == nil then
        -- No section has a limit (a class with Attendees only): no counts to show.
        items = { { mode = "signup", label = GetString(SI_FURYSGUILDTOOLSET_ASK_FOR_SIGN_UPS) }, { mode = "now", label = GetString(SI_FURYSGUILDTOOLSET_ASK_PEOPLE_TO_JOIN_NOW) } }
    else
        items = {
            { mode = "signup", label = string.format(GetString(SI_FURYSGUILDTOOLSET_ASK_FOR_SIGN_UPS_2), signup ~= "" and signup or GetString(SI_FURYSGUILDTOOLSET_NO_OPEN_SIGN_UP_SLOTS)) },
            { mode = "now", label = string.format(GetString(SI_FURYSGUILDTOOLSET_ASK_FOR_REPLACEMENTS_JOIN_NOW), now ~= "" and now or GetString(SI_FURYSGUILDTOOLSET_GROUP_IS_FULL)) },
        }
    end
    if state.mode == "now" then items[1], items[2] = items[2], items[1] end
    -- 1.34.75 (Albert): Copy for Discord also offers a ping for the missing sign-ups only.
    if missing then
        local n = #state.missing
        items[#items + 1] = { mode = "missing", label = n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_PING_MISSING_SIGN_UPS), n) or GetString(SI_FURYSGUILDTOOLSET_PING_MISSING_SIGN_UPS_NOBODY_MISSING) }
    end
    return items
end

-- 2026.12.13.10: Find people: Advertise in guilds and Copy for Discord as submenus, Group Finder.
function Events:FindPeopleMenu(control)
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    local function Sub(missing, fn)
        local entries = {}
        for _, item in ipairs(self:AdItems(state, missing)) do
            local mode = item.mode
            entries[#entries + 1] = { label = item.label, callback = function() fn(mode) end }
        end
        return entries
    end
    ClearMenu()
    AddCustomSubMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS), Sub(false, function(mode) self:Advertise(mode) end))
    AddCustomSubMenuItem(GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), Sub(true, function(mode) self:CopyForDiscord(mode) end))
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_GROUP_FINDER_LISTING), function() self:AskListing() end)
    ShowMenu(control)
end

-- Guild ads: one guild at a time. The next guild's ad goes in the chat box after you send
-- the one before it.
function Events:Advertise(mode)
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    if CHAT_SYSTEM:IsTextEntryOpen() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_TYPING_IN_CHAT_SEND))
        return
    end
    local posts = {}
    mode = mode or state.mode
    local open = mode == "now" and state.openNow or state.openSignup
    if next(open) ~= nil and self:NeedText(state, open) == "" then
        U.Print(mode == "now" and (GetString(SI_FURYSGUILDTOOLSET_YOUR_GROUP_HAS_EVERY_SLOT_FILLED)) or GetString(SI_FURYSGUILDTOOLSET_EVERY_SIGN_UP_SLOT_IS_TAKEN))
        return
    end
    local template = mode == "now" and self.sv.adText or (self.sv.signupAdText or Events.defaults.signupAdText)
    if not Invite:IsOn() then template = WithoutCode(template) end
    local text = Fill(template, self:Values(state, nil, open))
    if #text > MAX_CHAT then text = text:sub(1, MAX_CHAT) end
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if self.sv.adGuilds[guildId] then posts[#posts + 1] = { channel = GUILD_CHANNELS[i], guildId = guildId, text = text } end
    end
    if #posts == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TICK_THE_GUILDS_TO_ADVERTISE_IN))
        return
    end
    self.adQueue = { posts = posts, total = #posts }
    EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    if #posts > 1 then
        local me = GetDisplayName()
        EVENT_MANAGER:RegisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL, function(_, channelType, _, _, _, fromDisplayName)
            local queue = self.adQueue
            if queue and queue.current and channelType == queue.current.channel and fromDisplayName == me then
                zo_callLater(function() if self.adQueue == queue and not CHAT_SYSTEM:IsTextEntryOpen() then self:NextAd() end end, 300)
            end
        end)
    end
    self:NextAd()
end

function Events:NextAd()
    local queue = self.adQueue
    local post = table.remove(queue.posts, 1)
    if not post then
        self.adQueue = nil
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
        return
    end
    queue.current = post
    if #queue.posts == 0 then
        self.adQueue = nil
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    end
    StartChatInput(post.text, post.channel)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_AD_FOR_IS_IN_THE_CHAT), U.GuildName(post.guildId),
        queue.total - #queue.posts, queue.total, #queue.posts > 0 and (GetString(SI_FURYSGUILDTOOLSET_THE_NEXT_GUILD_S_FOLLOWS)) or "")
end

-- Discord (1.20.2) ---------------------------------------------------------------------------
-- Discord takes far more than game chat: headers, bold, block quotes, :emoji: shortcodes (Discord
-- turns them into emoji when you send), <t:...> timestamps that show in each reader's own time
-- zone, and up to 2000 characters. The text stays plain ASCII so the game's text box keeps it.

local DISCORD_MAX = 2000
local DISCORD_EMOJI = { tank = ":shield:", heal = ":green_heart:", dps = ":crossed_swords:", any = ":busts_in_silhouette:", standby = ":hourglass:" }
local DISCORD_ROLE = { tank = { "Tank", "Tanks" }, heal = { "Healer", "Healers" }, dps = { "DPS", "DPS" } }

-- Names and titles can hold * _ ~ ` | > that Discord would read as formatting.
local function DiscordEscape(text)
    return (tostring(text or ""):gsub("([%*_~`|>\\])", "\\%1"))
end

-- "<t:1795470000:F> (<t:1795470000:R>)": Discord shows the date and "in 2 hours" in each
-- reader's own time zone. The post's own text when the time can't be read.
local function DiscordWhen(state, style)
    if state.startTs then return string.format("<t:%d:%s> (<t:%d:R>)", state.startTs, style or "F", state.startTs) end
    return state.ev.time and DiscordEscape(state.ev.time) or nil
end

-- One line per role with a limit: ":shield: **Tanks:** 1 open (1/2 signed up)" or
-- ":green_heart: **Healers:** full :white_check_mark:". Nothing when no section has a limit.
local function DiscordOpenLines(state, open, now)
    local maxOf = {}
    for _, section in ipairs(state.ev.sections) do
        if section.max and (ROLE_OF_KIND[section.kind] or section.kind == "any") then
            maxOf[section.kind] = (maxOf[section.kind] or 0) + section.max
        end
    end
    local lines = {}
    for _, kind in ipairs({ "tank", "heal", "dps", "any" }) do
        local n = open[kind]
        if n and maxOf[kind] then
            local label = kind == "any" and (GetString(SI_FURYSGUILDTOOLSET_SPOTS)) or DISCORD_ROLE[kind][2]
            -- Taken = the limit minus the open slots, so walk-ins in your group count too.
            local count = string.format("(%d/%d %s)", math.max(0, maxOf[kind] - n), maxOf[kind], now and (GetString(SI_FURYSGUILDTOOLSET_HERE_2)) or GetString(SI_FURYSGUILDTOOLSET_TAKEN_2))
            if n > 0 and kind ~= "any" then
                -- 1.26.9 (Albert): "@Tank" pings the server's Tank role when the message is
                -- sent. Outside the ** so Discord reads it as a mention. Only open roles ping.
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_2), DISCORD_EMOJI[kind], DISCORD_ROLE[kind][1], n, count)
            elseif n > 0 then
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_3), DISCORD_EMOJI[kind], label, n, count)
            else
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_FULL_WHITE_CHECK_MARK), DISCORD_EMOJI[kind], label, count)
            end
        end
    end
    return lines
end

-- A sign-up's Discord name as a mention, "@Furyous", so Discord pings them when the message
-- is sent (1.26.8, Albert). Names on Sesh sheets have no @, so one is added. Not escaped:
-- Discord usernames use "_" and "." and an escaped name would not ping.
local function DiscordMention(person)
    local name = Trim(person.base or ""):gsub("^@+", "")
    if name == "" then return "" end
    return "@" .. name
end

-- A sheet role as a Discord role mention, "@MT" (1.26.9, Albert: anything that is a role in
-- Discord needs the @ to ping). Standby / Tentative / Absent and Attending aren't roles: nil.
local NOT_DISCORD_ROLES = { attending = true, attendees = true, ["sign-up"] = true, ["sign-ups"] = true, signups = true }
local function DiscordRoleTag(section)
    if section.kind == "standby" or section.kind == "out" then return nil end
    local name = Trim(section.name or ""):gsub("^@+", "")
    if name == "" or NOT_DISCORD_ROLES[zo_strlower(name)] then return nil end
    return "@" .. name
end

-- ":shield: **Tank (1/2):** @Furyous, @Marth Wolf", one line per section that isn't "out" (or
-- an empty standby).
-- withNames false gives counts only (for a long roster that would pass Discord's limit).
local function DiscordRoster(state, withNames)
    local lines = {}
    for _, section in ipairs(state.ev.sections) do
        if section.kind ~= "out" and not (section.kind == "standby" and #section.people == 0) then
            local count = section.max and string.format("%d/%d", #section.people, section.max) or tostring(#section.people)
            local tag = DiscordRoleTag(section)
            local line = tag and string.format("%s %s **(%s)**", DISCORD_EMOJI[section.kind] or ":small_blue_diamond:", tag, count)
                or string.format("%s **%s (%s)**", DISCORD_EMOJI[section.kind] or ":small_blue_diamond:", DiscordEscape(section.name), count)
            if withNames and #section.people > 0 then
                local names = {}
                for _, person in ipairs(section.people) do names[#names + 1] = DiscordMention(person) end
                line = line .. ": " .. table.concat(names, ", ")
            end
            lines[#lines + 1] = line
        end
    end
    return lines
end

-- 1.34.75 (Albert): a message for the missing sign-ups and no one else. Signed up, not in your
-- group, not Standby / Absent (state.missing). Names as @mentions so Discord pings them.
function Events:MissingText(state)
    local names, seen = {}, {}
    for _, info in ipairs(state.missing) do
        local name = DiscordMention(info.person)
        if name ~= "" and not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    local lines = { table.concat(names, " ") }
    local when = DiscordWhen(state, "t")
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_SIGNED_UP_FOR_WE_RE), DiscordEscape(state.ev.title), when and (" " .. when) or "")
    return table.concat(lines, "\n")
end

-- 2026.12.09.11 (Albert): once the group forms, a short role pings its waitlist, and Standby
-- (any role) is pinged when any role is short. Only people not in your group yet.
local function DiscordBackupLines(state, open, withNames)
    local waitOf, flex = {}, {}
    for _, info in ipairs(state.entries) do
        local section = info.section
        if not info.inGroup then
            if section.wait and open[section.wait] and open[section.wait] > 0 then
                waitOf[section.wait] = waitOf[section.wait] or {}
                table.insert(waitOf[section.wait], info.person)
            elseif section.flex then
                flex[#flex + 1] = info.person
            end
        end
    end
    local function Names(people)
        if not withNames then return string.format(GetString(#people == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), #people) end
        local names = {}
        for _, person in ipairs(people) do names[#names + 1] = DiscordMention(person) end
        return table.concat(names, ", ")
    end
    local lines = {}
    for _, kind in ipairs({ "tank", "heal", "dps", "any" }) do
        if waitOf[kind] then
            local label = kind == "any" and (GetString(SI_FURYSGUILDTOOLSET_WAITLIST_2)) or string.format(GetString(SI_FURYSGUILDTOOLSET_ROLE_WAITLIST), DISCORD_ROLE[kind][1])
            lines[#lines + 1] = string.format("> :hourglass: **%s:** %s", label, Names(waitOf[kind]))
        end
    end
    local short = false
    for _, n in pairs(open) do if n > 0 then short = true end end
    if short and #flex > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HOURGLASS_STANDBY_ANY_ROLE), Names(flex))
    end
    if #lines > 0 then lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NEXT_IN_LINE_LOG) end
    return lines
end

function Events:DiscordText(state, mode, withNames)
    if mode == "missing" then return self:MissingText(state) end
    local ev = state.ev
    local title = DiscordEscape(ev.title)
    local when = DiscordWhen(state, mode == "now" and "t" or "F")
    local lines = {}
    if mode == "signup" then
        local open = state.openSignup
        lines[#lines + 1] = "## :crossed_swords: " .. title
        if when then lines[#lines + 1] = ":calendar: " .. when end
        if (ev.minCP or 0) > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_STAR_CP), ev.minCP) end
        lines[#lines + 1] = ""
        if next(open) == nil then
            -- No section has a limit (Attendees only): there's always room (1.20.2; it used to
            -- say every slot was taken).
            local signed = 0
            for _, section in ipairs(ev.sections) do
                if section.kind ~= "standby" and section.kind ~= "out" then signed = signed + #section.people end
            end
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SPARKLES_ROOM_FOR_MORE_SIGNED_UP), signed)
        elseif self:NeedText(state, open) == "" then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_WHITE_CHECK_MARK_EVERY_SLOT_IS)
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_AS_STANDBY_IF_YOU)
        else
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_MEGA_STILL_OPEN)
            for _, line in ipairs(DiscordOpenLines(state, open, false)) do lines[#lines + 1] = line end
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLIPBOARD_SIGNED_UP)
        for _, line in ipairs(DiscordRoster(state, withNames)) do lines[#lines + 1] = line end
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_POINT_RIGHT_SIGN_UP_ON_THE)
    else
        local open = state.openNow
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ROTATING_LIGHT_IS_FORMING_UP_NOW), title)
        if when then lines[#lines + 1] = ":alarm_clock: " .. when end
        if (ev.minCP or 0) > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_STAR_CP), ev.minCP) end
        lines[#lines + 1] = ""
        if #state.missing > 0 then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_MAG_STILL_MISSING)
            -- One line per section: "> :shield: **Tank:** sshogrin".
            local order, namesOf = {}, {}
            for _, info in ipairs(state.missing) do
                local section = info.section
                if not namesOf[section] then order[#order + 1] = section; namesOf[section] = {} end
                local names = namesOf[section]
                names[#names + 1] = DiscordMention(info.person)
            end
            for _, section in ipairs(order) do
                local names = namesOf[section]
                local tag = DiscordRoleTag(section)
                lines[#lines + 1] = string.format("> %s %s %s", DISCORD_EMOJI[section.kind] or ":small_blue_diamond:", tag and (tag .. ":") or ("**" .. DiscordEscape(section.name) .. ":**"),
                    withNames and table.concat(names, ", ") or string.format(GetString(#names == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), #names))
            end
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_ARE_YOU_COMING_LOG_IN_AND)
        else
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_WHITE_CHECK_MARK_EVERYONE_WHO_SIGNED)
        end
        lines[#lines + 1] = ""
        if next(open) == nil then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SOS_ROOM_FOR_MORE)
        elseif self:NeedText(state, open) ~= "" then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SOS_NEED_NOW)
            for _, line in ipairs(DiscordOpenLines(state, open, true)) do lines[#lines + 1] = line end
            for _, line in ipairs(DiscordBackupLines(state, open, withNames)) do lines[#lines + 1] = line end
        else
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_WHITE_CHECK_MARK_THE_GROUP_IS)
        end
        if next(open) == nil or self:NeedText(state, open) ~= "" then
            lines[#lines + 1] = ""
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_POINT_RIGHT_WHISPER_IN_GAME_FOR), DiscordEscape(GetDisplayName()))
        end
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_UPDATED_T_R), GetTimeStamp())
    return table.concat(lines, "\n")
end

function Events:CopyForDiscord(mode)
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    mode = mode or state.mode
    if mode == "missing" and #state.missing == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_EVERYONE_WHO_SIGNED_UP_IS_IN)); return end
    local text = self:DiscordText(state, mode, true)
    -- A long roster: counts instead of names, so the message fits one Discord post.
    if #text > DISCORD_MAX then text = self:DiscordText(state, mode, false) end
    local Report = GT.Report
    Report.exportParts = { text }
    Report.exportTitle = GetString(SI_LIBFURY_W_COPY_FOR_DISCORD)
    Report.exportTitles = nil
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_DISCORD_MESSAGE_IS_IN_THE))
end

-- 2026.12.19.01 (Albert): Copy for ESO Logs. One line for the Archon app's "description for
-- the report" box, in the form he types by hand: "vLC Friday Fun Run with nUber".
-- 2026.12.19.02: ESO Logs did not fill in its {zone}/{progressDescription} tags for ESO logs
-- (tested by Albert), so GT writes the trial itself.

-- "vLC" for the trial you are in now, else for the trial the sheet names; nil when neither.
function Events:TrialShortName(ev)
    local zoneKey = Norm(zo_strformat("<<C:1>>", GetZoneNameById(GetZoneId(GetUnitZoneIndex("player")))))
    for short, key in pairs(TRIAL_ALIASES) do
        if key == zoneKey then
            local veteran = GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN
            return (veteran and "v" or "n") .. zo_strupper(short)
        end
    end
    local veteran, aliases = Events.WantsVeteran(ev)
    if aliases[1] then
        for short, key in pairs(TRIAL_ALIASES) do
            if key == aliases[1] then return (veteran and "v" or "n") .. zo_strupper(short) end
        end
    end
    return nil
end

function Events:EsoLogsText(state)
    local ev = state.ev
    -- The sesh title, without emoji (4-byte UTF-8) or extra spaces.
    local title = zo_strtrim((Printable(ev.title):gsub("%s+", " ")))
    if title == "" or title == "Sign-up sheet" then title = "Trial" end
    -- The trial in front, unless the title already starts with one ("vLC ...").
    local first = zo_strlower(title:match("^(%a+)") or "")
    local named = (first:sub(1, 1) == "v" or first:sub(1, 1) == "n") and TRIAL_ALIASES[first:sub(2)]
    local short = not named and self:TrialShortName(ev)
    if short then title = short .. " " .. title end
    -- Guild: the first guild ticked for Advertise in the Events settings, unless the title names it.
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if self.sv.adGuilds[guildId] then
            local guildName = U.GuildName(guildId)
            if not zo_strlower(title):find(zo_strlower(guildName), 1, true) then
                title = title .. " with " .. guildName
            end
            break
        end
    end
    return title
end

function Events:CopyForEsoLogs()
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    local Report = GT.Report
    Report.exportParts = { self:EsoLogsText(state) }
    Report.exportTitle = GetString(SI_FURYSGUILDTOOLSET_COPY_FOR_ESO_LOGS)
    Report.exportTitles = nil
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO_2)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_ESO_LOGS_DESCRIPTION_IS_IN))
end

-- Group Finder ---------------------------------------------------------------------------

-- Picks the trial in the Group Finder that the post names (full name, or vSS / nSS style
-- short names), Veteran unless the post says normal. Sets the draft's category and options. Returns
-- "Sunspire (Normal)" or nil when no trial is named.
-- Veteran unless the post says normal (Albert, 1.16.10): "normal" anywhere, or an nSS-style
-- short name, makes it Normal. Also returns the trial short names it saw ("ss" -> "sunspire").
function Events.WantsVeteran(ev)
    local text = zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n"))
    -- Plain ifs (1.16.9): in game "(find(...) or ...) and true or false" gave a number.
    local veteran = true
    if text:find("normal", 1, true) then veteran = false end
    local aliases = {}
    for word in text:gmatch("%a+") do
        local prefix, rest = word:sub(1, 1), word:sub(2)
        if (prefix == "v" or prefix == "n") and TRIAL_ALIASES[rest] then
            aliases[#aliases + 1] = TRIAL_ALIASES[rest]
            if prefix == "n" then veteran = false end
        elseif #word >= 3 and TRIAL_ALIASES[word] then
            aliases[#aliases + 1] = TRIAL_ALIASES[word]
        end
    end
    return veteran, aliases
end

function Events:PickTrial(ev)
    local text = zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n"))
    local flat = Norm(text)
    local veteran, aliases = Events.WantsVeteran(ev)

    SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_TRIAL)
    UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
    -- Trials list the difficulty as the first choice (Normal, Veteran) and the trial second.
    local numDifficulties = GetGroupFinderUserTypeGroupListingNumPrimaryOptions(DRAFT)
    local difficulty = (veteran and numDifficulties >= 2) and 2 or 1
    -- 2026.12.21.08: the game's own words for Veteran and Normal, so it works in every game language.
    local wanted = zo_strlower(GetString(veteran and SI_DUNGEONDIFFICULTY2 or SI_DUNGEONDIFFICULTY1))
    for i = 1, numDifficulties do
        local name = zo_strlower(GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, i))
        if wanted ~= "" and name:find(wanted, 1, true) then difficulty = i end
    end
    -- The trial list needs an options update after the difficulty (1.16.7 without it found no
    -- trial). The difficulty is set again after the trial in case the update changed it (1.16.8).
    SetGroupFinderUserTypeGroupListingPrimaryOption(DRAFT, difficulty)
    UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
    self.listingDifficulty = difficulty

    local options = {}
    for i = 1, GetGroupFinderUserTypeGroupListingNumSecondaryOptions(DRAFT) do
        local name = GetGroupFinderUserTypeGroupListingSecondaryOptionByIndex(DRAFT, i)
        options[i] = { name = name, key = Norm((name:gsub("%b()", ""))) }
    end
    local pick
    for i, option in ipairs(options) do
        if not pick and #option.key >= 4 and flat:find(option.key, 1, true) then pick = i end
    end
    for _, alias in ipairs(aliases) do
        for i, option in ipairs(options) do
            if not pick and option.key:find(alias, 1, true) then pick = i end
        end
    end
    if not pick then return nil end
    SetGroupFinderUserTypeGroupListingSecondaryOption(DRAFT, pick)
    local _, difficultySet = GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, difficulty)
    if not difficultySet then
        SetGroupFinderUserTypeGroupListingPrimaryOption(DRAFT, difficulty)
        SetGroupFinderUserTypeGroupListingSecondaryOption(DRAFT, pick)
    end
    local primary = GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, difficulty)
    return string.format("%s (%s)", options[pick].name, primary ~= "" and primary or (veteran and (GetString(SI_DUNGEONDIFFICULTY2)) or GetString(SI_DUNGEONDIFFICULTY1)))
end

-- Players per role for the listing (1.15.3, Albert): the whole group, not the open slots. The
-- Group Finder shows itself who is there and what's still needed. Each role is the limit of its
-- sign-up section; a trial with no limit for a role gets 2 tanks, 2 healers, 8 DPS. Never fewer
-- than already play that role in the group, never more than the listing's size (DPS trimmed
-- first). nil when nothing gives a number (a custom event with no limits).
local TRIAL_ROLES = { tank = 2, heal = 2, dps = 8 }
function Events:ListingRoles(state, isTrial)
    local numRoles = GetGroupFinderUserTypeGroupListingNumRoles(DRAFT)
    local limit = {}
    for _, section in ipairs(state.ev.sections) do
        if ROLE_OF_KIND[section.kind] and section.max then limit[section.kind] = (limit[section.kind] or 0) + section.max end
    end
    if not isTrial and next(limit) == nil then return nil, numRoles end
    local desired, total = {}, 0
    for kind, role in pairs(ROLE_OF_KIND) do
        local want = limit[kind] or (isTrial and TRIAL_ROLES[kind]) or 0
        desired[role] = math.max(want, GetGroupFinderUserTypeGroupListingAttainedRoleCount(DRAFT, role))
        total = total + desired[role]
    end
    for _, role in ipairs({ LFG_ROLE_DPS, LFG_ROLE_HEAL, LFG_ROLE_TANK }) do
        local floor = GetGroupFinderUserTypeGroupListingAttainedRoleCount(DRAFT, role)
        while total > numRoles and desired[role] > floor do
            desired[role] = desired[role] - 1
            total = total - 1
        end
    end
    return desired, numRoles
end

-- The trial's playstyle from the post (1.16.0, Albert): "trainer" or "training" is
-- Educational, "zerg" or "loot run" is Speed Run, anything else Standard. Picked by the game's
-- own names for the playstyles. Returns the playstyle value and its name.
function Events:PickPlaystyle(ev)
    local text = zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n"))
    local want = "standard"
    if text:find("trainer") or text:find("training") then
        want = "educat"
    elseif text:find("zerg") or text:find("loot%s*run") then
        want = "speed"
    end
    for flag in ZO_FlagHelpers.FlagIterator(GROUP_FINDER_PLAYSTYLE_ITERATION_BEGIN, GROUP_FINDER_PLAYSTYLE_ITERATION_END) do
        local name = GetString("SI_GROUPFINDERPLAYSTYLE", flag)
        if zo_strlower(name):find(want, 1, true) then return flag, name end
    end
    return nil
end

-- "2 tanks, 2 healers, 8 DPS" for the listing's roles.
local function RolesText(desired)
    local parts = {}
    for _, kind in ipairs({ "tank", "heal", "dps" }) do
        local n = desired[ROLE_OF_KIND[kind]]
        parts[#parts + 1] = string.format("%d %s", n, NEED_WORDS[kind][n == 1 and 1 or 2])
    end
    return table.concat(parts, ", ")
end

-- Voice (1.16.1, Albert): a post with "learn" in it needs voice chat. The listing ticks Voice
-- Chat Required and says VOICE REQUIRED in the title and the description.
local VOICE = "VOICE REQUIRED"
local function NeedsVoice(ev)
    return zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n")):find("learn") ~= nil
end

-- The listing's description: the description from the sesh post (1.15.2, Albert). The Group
-- Finder shows the roles filled and needed itself. Paragraphs are joined; a list of short lines
-- becomes "a, b, c"; a line like "THERE ARE REQUIREMENTS" takes the list under it ("...: a, b").
-- The first line is left out when it's the title again in capitals. Cut at a word to the limit.
function Events:ListingDescription(state)
    local ev = state.ev
    local paragraphs, current = {}, {}
    for _, line in ipairs(ev.desc) do
        line = Trim(Printable(line))
        if line == "" then
            if #current > 0 then paragraphs[#paragraphs + 1] = current; current = {} end
        else
            current[#current + 1] = line
        end
    end
    if #current > 0 then paragraphs[#paragraphs + 1] = current end
    local first = paragraphs[1]
    if first and #first == 1 and first[1] == first[1]:upper() and first[1]:find("%a") then table.remove(paragraphs, 1) end

    local parts = {}
    local i = 1
    while i <= #paragraphs do
        local text = table.concat(paragraphs[i], ", ")
        local nextOne = paragraphs[i + 1]
        if #paragraphs[i] == 1 and nextOne and text:find(":$") then
            text = text .. " " .. table.concat(nextOne, ", ")
            i = i + 1
        elseif #paragraphs[i] == 1 and nextOne and zo_strlower(text):find("requir") and not text:find("[%.!%?]$") then
            text = text .. ": " .. table.concat(nextOne, ", ")
            i = i + 1
        end
        if not text:find("[%.!%?]$") then text = text .. "." end
        parts[#parts + 1] = text
        i = i + 1
    end
    local description = table.concat(parts, " ")
    local max = GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH
    local voice = NeedsVoice(ev) and (VOICE .. ". ") or ""
    max = max - #voice
    if #description > max then
        -- Cut after the last sentence or list item that fits; at a word if that leaves too little.
        local head = description:sub(1, max)
        local cut = head:match("^(.*[%.!%?,])%s") or ((#description == max + 1 or description:sub(max + 1, max + 1) == " ") and head:match("^(.*[%.!%?,])$"))
        if not cut or #cut < max / 2 then cut = description:sub(1, max + 1):match("^(.*)%s") or head end
        description = Trim(cut):gsub("[,:;]$", "")
    end
    return voice .. description
end

-- A title the Group Finder takes (1.13.3): letters and spaces only (digits, emoji and symbols
-- become spaces), single spaces, cut at a word to the length limit, ending with a letter.
-- The game allows "four hyphens, apostrophes, or spaces at most" in a title (Albert's test,
-- 1.16.5), so five words. Too many words: day names go first, then words from the end.
local MAX_TITLE_WORDS = 5
local DAY_NAMES = { monday = true, tuesday = true, wednesday = true, thursday = true, friday = true, saturday = true, sunday = true }
local function FitWords(title, maxWords)
    local words = {}
    for word in title:gmatch("%S+") do words[#words + 1] = word end
    for i = #words, 1, -1 do
        if #words > maxWords and DAY_NAMES[zo_strlower(words[i])] then table.remove(words, i) end
    end
    while #words > maxWords do table.remove(words) end
    return table.concat(words, " ")
end

local function CleanTitle(text, max, maxWords)
    local title = Printable(text):gsub("[^%a%s]", " "):gsub("%s+", " ")
    title = FitWords(Trim(title), maxWords or MAX_TITLE_WORDS)
    max = max or GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH
    if #title > max then
        local cut = title:sub(1, max + 1):match("^(.*)%s") or title:sub(1, max)
        title = Trim(cut)
    end
    return (title:gsub("[^%a]+$", ""))
end

local function WithVoiceTitle(title)
    if title:find(VOICE, 1, true) then return title end
    local base = CleanTitle(title, GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH - #VOICE - 1, MAX_TITLE_WORDS - 2)
    return base ~= "" and (base .. " " .. VOICE) or VOICE
end

-- Text cut at a word to max characters.
local function CutAtWord(text, max)
    if #text <= max then return text end
    return Trim(text:sub(1, max + 1):match("^(.*)%s") or text:sub(1, max))
end

local function TitleOK(title)
    return title ~= "" and #title <= GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH
        and #{ IsValidGroupFinderListingTitle(title) } == 0   -- 1.15.1: count violations like ZOS does (select("#") counted a nil return as one)
end

function Events:AskListing()
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    if HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_ALREADY_HAVE_A_GROUP_FINDER))
        return
    end
    if not IsUnitSoloOrGroupLeader("player") then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ONLY_THE_GROUP_LEADER_CAN_CREATE))
        return
    end
    local ev = state.ev
    local trial = self:PickTrial(ev)
    if not trial then SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_CUSTOM) end
    local description = self:ListingDescription(state)
    local maxDesc = GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH
    if #description > maxDesc then description = description:sub(1, maxDesc) end
    local roles = self:ListingRoles(state, trial ~= nil)
    local _, playstyle = self:PickPlaystyle(ev)
    if trial and playstyle then trial = trial .. ", " .. playstyle end
    self:OpenInput({
        title = GetString(SI_FURYSGUILDTOOLSET_GROUP_FINDER_LISTING),
        hint = string.format(GetString(SI_FURYSGUILDTOOLSET_FIRST_LINE_THE_LISTING_S_TITLE),
            GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH, maxDesc,
            trial and string.format(GetString(SI_FURYSGUILDTOOLSET_ACTIVITY_TRIAL), trial) or GetString(SI_FURYSGUILDTOOLSET_ACTIVITY_CUSTOM_NO_TRIAL_NAMED_IN),
            (ev.minCP or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_REQUIRES_CP), ev.minCP) or "",
            roles and string.format(GetString(SI_FURYSGUILDTOOLSET_GROUP_ROLES_THE_GROUP_FINDER_SHOWS), RolesText(roles)) or ""),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_CREATE_LISTING),
        okTip = GetString(SI_FURYSGUILDTOOLSET_CREATES_THE_GROUP_FINDER_LISTING_ACCEPT),
        text = (NeedsVoice(ev) and WithVoiceTitle(ev.title) or CleanTitle(ev.title)) .. "\n" .. description,
        onOk = function(text) self:CreateListing(text) end,
    })
end

-- 1.16.6: the Group Finder lists a trial at your own difficulty (the game's window switches
-- it with SetVeteranDifficulty when you pick Normal or Veteran), so switch it the same way and
-- create the listing once the game says it changed (or after 3 seconds).
function Events:SwitchDifficultyThen(veteran, fn)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_SWITCHING_YOUR_DIFFICULTY_TO_FOR_THE), veteran and (GetString(SI_DUNGEONDIFFICULTY2)) or GetString(SI_DUNGEONDIFFICULTY1))
    local done = false
    local function Go()
        if done then return end
        done = true
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_VETERAN_DIFFICULTY_CHANGED)
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED)
        fn()
    end
    local function Later() zo_callLater(Go, 300) end
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_VETERAN_DIFFICULTY_CHANGED, Later)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED, Later)
    zo_callLater(Go, 3000)
    SetVeteranDifficulty(veteran)
end

-- "Veteran" or "Normal": the group's difficulty, or yours when you are solo.
function Events.YourDifficulty()
    local veteran
    if IsUnitGrouped("player") then veteran = IsGroupUsingVeteranDifficulty() else veteran = IsUnitUsingVeteranDifficulty("player") end
    return veteran and "Veteran" or "Normal"
end

function Events:CreateListing(text, switched)
    local state = self:State()
    if not state then return end
    local ev = state.ev
    if not switched and self:PickTrial(ev) then
        local veteran = Events.WantsVeteran(ev)
        if (Events.YourDifficulty() == "Veteran") ~= veteran then
            self:SwitchDifficultyThen(veteran, function() self:CreateListing(text, true) end)
            return
        end
    end
    local title, description = text:match("^([^\n]*)\n?(.*)$")
    title = Trim(title)
    description = Trim(description):sub(1, GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH)
    -- Tidy the title instead of refusing it: digits and symbols out, cut to the limit. If the
    -- game still won't take it, fall back to the event's name, tidied the same way.
    -- Order (1.16.3): the event's name with VOICE REQUIRED, the event's name, then the trial's
    -- name. The first title the game refuses is kept so chat can say why.
    local typed = title
    local voice = NeedsVoice(ev)
    local names = { title, CleanTitle(title), CleanTitle(ev.title) }
    local pickedTrial = self:PickTrial(ev)
    local refused
    title = nil
    local function Try(candidate)
        if title or candidate == "" then return end
        if TitleOK(candidate) then title = candidate elseif not refused then refused = candidate end
    end
    if voice then for _, name in ipairs(names) do Try(WithVoiceTitle(name)) end end
    for _, name in ipairs(names) do Try(name) end
    if pickedTrial then
        if voice then Try(WithVoiceTitle(CleanTitle(pickedTrial))) end
        Try(CleanTitle(pickedTrial))
    end
    if voice and not description:find(VOICE, 1, true) then
        description = VOICE .. ". " .. CutAtWord(description, GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH - #VOICE - 2)
    end
    if not title then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GROUP_FINDER_WON_T_TAKE), typed, ZO_GroupFinder_GetGroupTitleViolationString(typed))
        return
    end
    if title ~= typed then
        local why = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GROUP_FINDER_TAKES_LETTERS_AND), MAX_TITLE_WORDS, GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH)
        if refused and #refused <= GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH then
            why = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_REFUSED), refused, ZO_GroupFinder_GetGroupTitleViolationString(refused))
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TITLE_CHANGED_TO), title, why)
    elseif voice and not title:find(VOICE, 1, true) and refused then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_DIDN_T_FIT_IN_THE_TITLE),
            VOICE, refused, #refused > GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH and (GetString(SI_FURYSGUILDTOOLSET_TOO_LONG_2)) or ZO_GroupFinder_GetGroupTitleViolationString(refused))
    end
    local trial = self:PickTrial(ev)
    if not trial then
        SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_CUSTOM)
        UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
        -- Custom listings pick a size: the smallest that fits everyone the post asks for.
        local wanted = 0
        for _, section in ipairs(ev.sections) do
            if section.kind ~= "standby" and section.kind ~= "out" then wanted = wanted + (section.max or #section.people) end
        end
        wanted = math.max(wanted, state.groupCount + 1)
        for size = GetGroupFinderUserTypeGroupSizeIterationBegin(DRAFT), GetGroupFinderUserTypeGroupSizeIterationEnd(DRAFT) do
            SetGroupFinderUserTypeGroupListingGroupSize(DRAFT, size)
            if GetGroupFinderUserTypeGroupListingNumRoles(DRAFT) >= wanted then break end
        end
    end
    if trial then
        local playstyle = self:PickPlaystyle(ev)
        if playstyle then SetGroupFinderUserTypeGroupListingPlaystyle(DRAFT, playstyle) end
    end
    SetGroupFinderUserTypeGroupListingRequiresVOIP(DRAFT, voice)
    SetGroupFinderUserTypeGroupListingTitle(DRAFT, title)
    SetGroupFinderUserTypeGroupListingDescription(DRAFT, description)
    local desired, numRoles = self:ListingRoles(state, trial ~= nil)
    SetGroupFinderUserTypeGroupListingEnforceRoles(DRAFT, desired ~= nil)
    if desired then
        local total = 0
        for _, role in ipairs({ LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }) do
            SetGroupFinderUserTypeGroupListingRoleCount(DRAFT, role, desired[role])
            total = total + desired[role]
        end
        SetGroupFinderUserTypeGroupListingRoleCount(DRAFT, LFG_ROLE_INVALID, math.max(0, numRoles - total))
    end
    -- CP last. Tick the box first, then the points, the same order as the game's own window
    -- (points set before the box didn't stick in game). Capped like the game's window caps it.
    local minCP = ev.minCP or 0
    SetGroupFinderUserTypeGroupListingRequiresChampion(DRAFT, minCP > 0)
    if minCP > 0 then
        local maxCP = GetMaxSpendableChampionPointsInAttribute() * GetNumChampionDisciplines()
        if minCP > maxCP then minCP = maxCP end
        SetGroupFinderUserTypeGroupListingChampionPoints(DRAFT, minCP)
        local ticked = DoesGroupFinderUserTypeGroupListingRequireChampion(DRAFT)
        local points = GetGroupFinderCreateGroupListingChampionPoints(DRAFT)
        if not ticked or points ~= minCP then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DIDN_T_TAKE_THE),
                minCP, ticked and tostring(points) or GetString(SI_FURYSGUILDTOOLSET_NONE))
        end
    end
    self.listingPending = true
    self.listingCP = minCP
    self.listingTrial = trial ~= nil
    RequestCreateGroupListing()
    local details = { minCP > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CP_5), minCP) or GetString(SI_FURYSGUILDTOOLSET_NO_CP_REQUIREMENT_IN_THE_POST) }
    if trial then
        local primaryText, secondaryText = GetGroupFinderUserTypeGroupListingOptionsSelectionText(DRAFT)
        table.insert(details, 1, string.format(GetString(SI_FURYSGUILDTOOLSET_POST_LISTING_YOUR_DIFFICULTY), trial, primaryText, secondaryText, Events.YourDifficulty()))
        self.listingDifficultyName = (GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, self.listingDifficulty))
    else
        table.insert(details, 1, GetString(SI_FURYSGUILDTOOLSET_NO_TRIAL_FOUND_IN_THE_POST))
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ASKING_THE_GAME_TO_CREATE_THE), title, table.concat(details, "; "))
end

function Events:OnListingResult(result)
    if not self.listingPending then return end
    self.listingPending = false
    if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_GROUP_FINDER_LISTING_IS_UP))
        local created = GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
        if (self.listingCP or 0) > 0 and not DoesGroupFinderUserTypeGroupListingRequireChampion(created) then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DROPPED_THE_CP_REQUIREMENT), self.listingCP)
        end
        if self.listingTrial then
            local _, isSet = GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(created, self.listingDifficulty)
            if not isSet then
                local primaryText, secondaryText = GetGroupFinderUserTypeGroupListingOptionsSelectionText(created)
                U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_LISTED_IT_AS_NOT), primaryText, secondaryText, self.listingDifficultyName or GetString(SI_FURYSGUILDTOOLSET_THE_POST_S), Events.YourDifficulty())
            end
        end
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GROUP_FINDER_LISTING_WASN_T), GetString("SI_GROUPFINDERACTIONRESULT", result))
    end
end

-- Settings ----------------------------------------------------------------------------------

function Events:BuildSettings(options)
    self.panel = GT.Settings:AddPage("Events", GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), self:SettingsControls(), true)
    GT.Settings:AddPointer(options, GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), GetString(SI_FURYSGUILDTOOLSET_SIGN_UPS_FROM_SESH_POSTS_OR),
        function() self:OpenSettings() end, function() return self.sv.enabled end)
end

function Events:OpenSettings()
    LibAddonMenu2:OpenToPanel(self.panel)
end

function Events:SettingsControls()
    local sv = self.sv
    local controls = {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_COPY_A_SIGN_UP_SHEET_IN_2) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_EVENTS), tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_EVENTS_TAB_AND_KEEPS),
          getFunc = function() return sv.enabled end, setFunc = function(v) self:SetEnabled(v) end, default = false },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_WHISPER_AND_MAIL_TEXTS), tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_RIGHT_CLICK_WHISPER_AND_MAIL) },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_TEXTS), text = GetString(SI_FURYSGUILDTOOLSET_YOU_CAN_USE_NAME_THEIR_DISCORD) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WHISPER), tooltip = GetString(SI_FURYSGUILDTOOLSET_GOES_IN_THE_CHAT_BOX_WHEN),
          getFunc = LibFury.SvGet(sv, "whisperText"), setFunc = LibFury.SvSet(sv, "whisperText"), default = Events.defaults.whisperText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_SUBJECT), tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_RIGHT_CLICK_MAIL_THE_MAIL),
          getFunc = LibFury.SvGet(sv, "mailSubject"), setFunc = LibFury.SvSet(sv, "mailSubject"), default = Events.defaults.mailSubject },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_TEXT), isMultiline = true, tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_RIGHT_CLICK_MAIL),
          getFunc = LibFury.SvGet(sv, "mailText"), setFunc = LibFury.SvSet(sv, "mailText"), default = Events.defaults.mailText },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_ADS_AND_INVITE_BY_CODE), tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THE_GROUP_FORMS_THE_TWO) },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GROUP_FORMS_MINUTES_BEFORE_START), min = 0, max = 60, step = 5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_BEFORE_THIS_ADS_ASK_PEOPLE_TO),
          getFunc = function() return sv.formUpMinutes or 15 end, setFunc = function(v) sv.formUpMinutes = v; self.cache = nil end, default = Events.defaults.formUpMinutes },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_AD_FOR_SIGN_UPS), tooltip = GetString(SI_FURYSGUILDTOOLSET_BEFORE_THE_GROUP_FORMS_ADVERTISE_IN),
          getFunc = function() return sv.signupAdText or Events.defaults.signupAdText end, setFunc = function(v) sv.signupAdText = v end, default = Events.defaults.signupAdText },
        { type = "description", title = GetString(SI_LIBFURY_AUTO_INVITE_2),
          text = GetString(SI_FURYSGUILDTOOLSET_INVITE_BY_CODE_IS_ON_THE) },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_AUTO_INVITE), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_AUTO_INVITE_TAB),
          disabled = function() return not sv.enabled end,
          func = function() GT.Report:Show("group") end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_AD_FOR_REPLACEMENTS), tooltip = GetString(SI_FURYSGUILDTOOLSET_ONCE_THE_GROUP_FORMS_ADVERTISE_IN),
          getFunc = LibFury.SvGet(sv, "adText"), setFunc = LibFury.SvSet(sv, "adText"), default = Events.defaults.adText },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GUILDS_TO_ADVERTISE_IN), tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILDS_ADVERTISE_IN_GUILDS_PUTS) },
    }
    for _, guildId in ipairs(U.GetGuildIds()) do
        local gid = guildId
        controls[#controls + 1] = { type = "checkbox", name = U.GuildName(gid), tooltip = GetString(SI_FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS_PUTS_THE_AD),
            getFunc = function() return sv.adGuilds[gid] == true end, setFunc = function(v) sv.adGuilds[gid] = v or nil end, default = false }
    end
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_DISCORD_NAMES), tip = GetString(SI_FURYSGUILDTOOLSET_THE_DISCORD_NAMES_YOU_MATCHED_TO) }
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_FORGET_ALL_MATCHED_ACCOUNTS), width = "half", isDangerous = true,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_FORGETS_EVERY_ACCOUNT_YOU_PICKED_FOR),
        warning = GetString(SI_FURYSGUILDTOOLSET_FORGETS_EVERY_DISCORD_NAME_TO_ACCOUNT),
        func = function()
            GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_FORGET_ALL_MATCHED_ACCOUNTS), GetString(SI_FURYSGUILDTOOLSET_FORGET_EVERY_ACCOUNT_YOU_PICKED_FOR), function()
                sv.map = {}
                self.cache = nil
                GT.Report:RefreshIfShown()
                U.Print(GetString(SI_FURYSGUILDTOOLSET_FORGOT_EVERY_MATCHED_ACCOUNT))
            end)
        end }
    return controls
end
