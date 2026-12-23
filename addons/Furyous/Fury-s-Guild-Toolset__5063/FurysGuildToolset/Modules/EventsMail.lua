-- Weekly mail (2026.12.13.01-.02, Albert): the Events tab's second view; since 2026.12.13.10 the
-- Guild mail section of the Communications tab (Crier.lua). You copy the week from the
-- sesh calendar page (the day numbers, event names and times), paste it here, and the Toolset
-- writes one guild mail from it with your mail template. Send gives it to the whole guild (or the
-- ranks you pick) with the game's guild mail, and deletes the last weekly mail the Toolset sent in
-- that guild first. Mails you wrote yourself are never touched.
--
-- Written from the ESO API and the ZOS UI source (guildmailmanagement_keyboard.lua):
--   RequestSendGuildMail(guildId, subject, body, rankId...)   no rank ids = all ranks
--   RequestDeleteGuildMail(id), EVENT_CREATE_GUILD_MAIL_RESULT / EVENT_DELETE_GUILD_MAIL_RESULT
--   GetNextValidGuildMailIdForGuild, GetGuildMailItemInfo, GetNumActiveGuildMailsForGuild,
--   MAX_GUILD_MAIL_PER_GUILD, GUILD_PERMISSION_SEND_DELETE_GUILD_MAILER
-- Nothing is sent without your click on Send. The reminder only shows a pop-up.
-- Part of Events, so it is off while Events is off.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events

local MAX_PASTE = 12000
local BODY_BOX_CHARS = 2000            -- the box takes more than a mail does, so the counter can say "too long"
local ANSWER_WAIT_MS = 15000           -- no answer from the game by then: say so and unlock Send
local REMIND_CHECK_MS = 60000          -- the reminder looks at the clock once a minute (only while one is set)
local LATER_SECONDS = 2 * 3600         -- "Later today"
local SEND_EVENT = "FurysGuildToolset_EventsMailSend"
local DELETE_EVENT = "FurysGuildToolset_EventsMailDelete"
local UPDATE_EVENT = "FurysGuildToolset_EventsMailUpdate"
local REMIND_EVENT = "FurysGuildToolset_EventsMailRemind"
local REMIND_LOGIN_EVENT = "FurysGuildToolset_EventsMailRemindLogin"

local DAY_SHORT = { GetString(SI_FURYSGUILDTOOLSET_SUN), GetString(SI_FURYSGUILDTOOLSET_MON), GetString(SI_FURYSGUILDTOOLSET_TUE), GetString(SI_FURYSGUILDTOOLSET_WED), GetString(SI_FURYSGUILDTOOLSET_THU), GetString(SI_FURYSGUILDTOOLSET_FRI), GetString(SI_FURYSGUILDTOOLSET_SAT) }
local DAY_LONG = { GetString(SI_FURYSGUILDTOOLSET_SUNDAY), GetString(SI_FURYSGUILDTOOLSET_MONDAY), GetString(SI_FURYSGUILDTOOLSET_TUESDAY), GetString(SI_FURYSGUILDTOOLSET_WEDNESDAY), GetString(SI_FURYSGUILDTOOLSET_THURSDAY), GetString(SI_FURYSGUILDTOOLSET_FRIDAY), GetString(SI_FURYSGUILDTOOLSET_SATURDAY) }
local MONTH_SHORT = { GetString(SI_FURYSGUILDTOOLSET_JAN), GetString(SI_FURYSGUILDTOOLSET_FEB), GetString(SI_FURYSGUILDTOOLSET_MAR), GetString(SI_FURYSGUILDTOOLSET_APR), GetString(SI_FURYSGUILDTOOLSET_MAY), GetString(SI_FURYSGUILDTOOLSET_JUN), GetString(SI_FURYSGUILDTOOLSET_JUL), GetString(SI_FURYSGUILDTOOLSET_AUG), GetString(SI_FURYSGUILDTOOLSET_SEP), GetString(SI_FURYSGUILDTOOLSET_OCT), GetString(SI_FURYSGUILDTOOLSET_NOV), GetString(SI_FURYSGUILDTOOLSET_DEC) }

local DEFAULT_TEMPLATE = {
    subject = GetString(SI_FURYSGUILDTOOLSET_EVENTS_THIS_WEEK_DATES),
    zone = "Central",
    foot = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_IN_OUR_DISCORD_NOT),
    invite = "",
    -- 2026.12.13.04 (Albert: "you're not going to let this other guild's addon out fancy you?"):
    layout = "day",                               -- day = a [Wednesday, Dec 16] header per day; line = one line per event
    colors = "gold",                              -- 2026.12.13.04 only; read by MailLook when headColor etc. are missing
    heading = GetString(SI_FURYSGUILDTOOLSET_GUILD_THIS_WEEK_S_EVENTS),  -- the first line; empty = none
    icon = true,                                  -- 2026.12.13.04 only (see colors)
}
local MAIL_DIM = "9A9A9A"
-- 2026.12.13.06 (Albert: "options for Colors and Icons"): a heading color and a note color, each
-- picked from this list, and one of these icons at one of three sizes. Old templates (colors /
-- icon) read as before: see MailLook. Every icon here is one Fury addons already draw.
local PALETTE = {
    { id = "violet", label = GetString(SI_FURYSGUILDTOOLSET_FURY_VIOLET), hex = "A08CFF" },
    { id = "gold", label = GetString(SI_LIBFURY_W_GOLD), hex = "E8C66B" },
    { id = "sky", label = GetString(SI_FURYSGUILDTOOLSET_SKY_BLUE), hex = "5CC2FF" },
    { id = "green", label = GetString(SI_FURYSGUILDTOOLSET_GREEN), hex = "7BD88F" },
    { id = "teal", label = GetString(SI_FURYSGUILDTOOLSET_TEAL), hex = "4FD1C5" },
    { id = "red", label = GetString(SI_FURYSGUILDTOOLSET_RED), hex = "FF6B6B" },
    { id = "orange", label = GetString(SI_FURYSGUILDTOOLSET_ORANGE), hex = "FFA94D" },
    { id = "pink", label = GetString(SI_FURYSGUILDTOOLSET_PINK), hex = "FF8AD8" },
    { id = "white", label = GetString(SI_FURYSGUILDTOOLSET_WHITE), hex = "FFFFFF" },
    { id = "silver", label = GetString(SI_FURYSGUILDTOOLSET_SILVER), hex = "B8B8C8" },
    { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NONE_NO_COLOR) },
}
local MAIL_ICONS = {
    { id = "calendar", label = GetString(SI_FURYSGUILDTOOLSET_CALENDAR), path = "EsoUI/Art/Icons/MapKey/mapkey_events.dds" },
    { id = "guilds", label = GetString(SI_FURYSGUILDTOOLSET_GUILDS), path = "EsoUI/Art/MainMenu/menuBar_guilds_up.dds" },
    { id = "heraldry", label = GetString(SI_WINDOW_TITLE_GUILD_HERALDRY), path = "EsoUI/Art/Guild/tabIcon_heraldry_up.dds" },
    { id = "achievement", label = GetString(SI_LIBFURY_W_ACHIEVEMENT), path = "EsoUI/Art/Journal/journal_tabIcon_achievements_up.dds" },
    { id = "champion", label = GetString(SI_FURYSGUILDTOOLSET_CHAMPION_STAR), path = "EsoUI/Art/Champion/champion_icon.dds" },
    { id = "mail", label = GetString(SI_FURYSGUILDTOOLSET_MAIL), path = "EsoUI/Art/MainMenu/menuBar_mail_up.dds" },
    { id = "housing", label = GetString(SI_FURYSGUILDTOOLSET_HOUSING), path = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds" },
    { id = "tank", label = GetString(SI_LIBFURY_W_TANK_SHIELD), path = "EsoUI/Art/LFG/LFG_tank_up.dds" },
    { id = "aldmeri", label = GetString(SI_FURYSGUILDTOOLSET_ALDMERI_BANNER), path = "EsoUI/Art/Guild/guildBanner_icon_aldmeri.dds" },
    { id = "daggerfall", label = GetString(SI_FURYSGUILDTOOLSET_DAGGERFALL_BANNER), path = "EsoUI/Art/Guild/guildBanner_icon_daggerfall.dds" },
    { id = "ebonheart", label = GetString(SI_FURYSGUILDTOOLSET_EBONHEART_BANNER), path = "EsoUI/Art/Guild/guildBanner_icon_ebonheart.dds" },
    { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NO_ICON) },
}
local ICON_SIZES = {
    { id = 24, label = GetString(SI_FURYSGUILDTOOLSET_SMALL) },
    { id = 32, label = GetString(SI_FURYSGUILDTOOLSET_MEDIUM) },
    { id = 40, label = GetString(SI_FURYSGUILDTOOLSET_LARGE) },
}
local function FindById(list, id)
    for _, item in ipairs(list) do if item.id == id then return item end end
end
-- The template's colors and icon: the new fields, or what the old ones (2026.12.13.04) meant.
local function MailLook(tpl)
    local old = tpl.colors
    local head = tpl.headColor or (old == "fury" and "violet") or (old == "none" and "none") or "gold"
    local note = tpl.noteColor or (old == "none" and "none") or "sky"
    local icon = tpl.iconId or ((tpl.icon == false) and "none") or "calendar"
    local size = tonumber(tpl.iconSize) or 32
    local h, n, i = FindById(PALETTE, head), FindById(PALETTE, note), FindById(MAIL_ICONS, icon)
    return h and h.hex, n and n.hex, i and i.path and string.format("|t%d:%d:%s|t", size, size, i.path)
end
-- 2026.12.13.07 (Albert: "more options for Look"): six looks, and empty days shown or skipped.
local LAYOUT_CHOICES = {
    { id = "day", label = GetString(SI_FURYSGUILDTOOLSET_BY_DAY_BRACKETS) },
    { id = "banner", label = GetString(SI_FURYSGUILDTOOLSET_BANNER_DAYS) },
    { id = "agenda", label = GetString(SI_FURYSGUILDTOOLSET_AGENDA) },
    { id = "timefirst", label = GetString(SI_FURYSGUILDTOOLSET_TIME_FIRST) },
    { id = "compact", label = GetString(SI_FURYSGUILDTOOLSET_COMPACT_A_LINE_PER_DAY) },
    { id = "line", label = GetString(SI_FURYSGUILDTOOLSET_ONE_LINE_PER_EVENT) },
}
local EMPTY_CHOICES = {
    { id = "skip", label = GetString(SI_FURYSGUILDTOOLSET_EMPTY_DAYS_SKIP) },
    { id = "show", label = GetString(SI_FURYSGUILDTOOLSET_EMPTY_DAYS_NO_EVENTS) },
}
local NO_EVENTS = GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS)
-- 2026.12.17.09 (Albert: "trader name and location"): a Trader: line under the heading, off by
-- default. The game's text already says where it is ("Zulgozu in Daggerfall"), as on its Home page.
local TRADER_CHOICES = {
    { id = "off", label = GetString(SI_FURYSGUILDTOOLSET_TRADER_LEAVE_OUT) },
    { id = "show", label = GetString(SI_FURYSGUILDTOOLSET_TRADER_UNDER_THE_HEADING) },
}
local ZONE_CHOICES = {
    { id = "Central", label = "Central" }, { id = "Eastern", label = "Eastern" },
    { id = "Mountain", label = "Mountain" }, { id = "Pacific", label = "Pacific" },
    { id = "UTC", label = "UTC" }, { id = "", label = GetString(SI_FURYSGUILDTOOLSET_NONE_NO_TIME_ZONE_IN_THE) },
}

-- Dates ----------------------------------------------------------------------------------------

local function Leap(y) return (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0 end
local function DaysIn(y, m)
    if m == 2 then return Leap(y) and 29 or 28 end
    if m == 4 or m == 6 or m == 9 or m == 11 then return 30 end
    return 31
end
-- Days since 1970-01-01 (proleptic Gregorian), for comparing and stepping dates.
local function DayNumber(y, m, d)
    y = (m <= 2) and (y - 1) or y
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end
local function WeekdayOf(y, m, d) return (DayNumber(y, m, d) + 4) % 7 end   -- 0 = Sunday
local function NextMonth(y, m) if m == 12 then return y + 1, 1 end return y, m + 1 end
local function PrevMonth(y, m) if m == 1 then return y - 1, 12 end return y, m - 1 end

-- Reading the sesh calendar copy ---------------------------------------------------------------

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- "8pm", "8 PM", "8:30pm", "8:30 p.m.", "20:00" -> "8 PM", "8:30 PM", "8 PM"; anything else -> nil.
local function TimeOf(text)
    local s = Trim(text):lower()
    local h, mi, ap = s:match("^(%d%d?):(%d%d)%s*([ap])%.?m%.?$")
    if not h then h, ap = s:match("^(%d%d?)%s*([ap])%.?m%.?$") end
    if h then
        h = tonumber(h)
        if h < 1 or h > 12 then return nil end
        local text2 = tostring(h)
        if mi and mi ~= "00" then text2 = text2 .. ":" .. mi end
        return text2 .. (ap == "a" and " AM" or " PM")
    end
    h, mi = s:match("^(%d%d?):(%d%d)$")
    if h then
        h = tonumber(h)
        if h > 23 then return nil end
        local ap2 = h >= 12 and " PM" or " AM"
        local h12 = h % 12
        if h12 == 0 then h12 = 12 end
        return tostring(h12) .. (mi ~= "00" and (":" .. mi) or "") .. ap2
    end
    return nil
end
Events.MailTimeOf = TimeOf

-- A line that starts with a time and goes on with the name ("8pm Friday Fun Run").
local function SplitLeadingTime(line)
    for _, pattern in ipairs({ "^(%d%d?:%d%d%s*[AaPp]%.?[Mm]%.?)%s+(.+)$", "^(%d%d?%s*[AaPp]%.?[Mm]%.?)%s+(.+)$", "^(%d%d?:%d%d)%s+(.+)$" }) do
        local t, rest = line:match(pattern)
        if t and TimeOf(t) then return TimeOf(t), Trim(rest) end
    end
    return nil
end

-- text: the copy from the sesh calendar page. today = { y =, m =, d = } (your own date).
-- A line that is only a number is a day of the month. The lines under it are that day's events:
-- a name, then (usually) its time. The month isn't in the copy: each smaller number after a
-- bigger one starts the next month, and the first number's month (last, this or next month) is
-- the one that puts all the days read nearest to today. Returns { { y, m, d, title, time }, ... }
-- and the first and last day read.
local function DayLine(raw)
    local n = Trim(raw:gsub("\194\160", " ")):match("^(%d%d?)$")
    n = n and tonumber(n)
    if n and n >= 1 and n <= 31 then return n end
    return nil
end

-- 2026.12.21.08: the first number's month. When last, this or next month makes the days read
-- cover today, that month (a whole month pasted on the 17th or later starts with 1, and was read
-- as next month). Otherwise, as before, the date with the first number nearest to today.
local function FirstMonth(text, today)
    local days = {}
    for raw in (tostring(text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local n = DayLine(raw)
        if n then days[#days + 1] = n end
    end
    local now = DayNumber(today.y, today.m, today.d)
    local py, pm = PrevMonth(today.y, today.m)
    local ny, nm = NextMonth(today.y, today.m)
    for _, start in ipairs({ { today.y, today.m }, { ny, nm }, { py, pm } }) do
        local y, m = start[1], start[2]
        local from = DayNumber(y, m, days[1])
        for i = 2, #days do
            if days[i] < days[i - 1] then y, m = NextMonth(y, m) end
        end
        if from <= now and now <= DayNumber(y, m, days[#days]) then return start[1], start[2] end
    end
    if days[1] - today.d > 15 then return py, pm end
    if today.d - days[1] > 15 then return ny, nm end
    return today.y, today.m
end

function Events.ParseCalendar(text, today)
    local list, first, last = {}, nil, nil
    local y, m, prevDay, day = nil, nil, nil, nil
    for raw in (tostring(text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local line = Trim(raw:gsub("\194\160", " "))
        if line ~= "" then
            local n = DayLine(raw)
            if n then
                if not y then
                    y, m = FirstMonth(text, today)
                elseif n < prevDay then
                    y, m = NextMonth(y, m)
                end
                prevDay = n
                if n <= DaysIn(y, m) then
                    day = { y = y, m = m, d = n }
                    first = first or day
                    last = day
                else
                    day = nil
                end
            elseif day then
                local time = TimeOf(line)
                if time then
                    -- A time on its own belongs to the event above it that has none yet.
                    local ev = list[#list]
                    if ev and ev.day == day and not ev.time then ev.time = time end
                else
                    local leadTime, rest = SplitLeadingTime(line)
                    list[#list + 1] = { day = day, y = day.y, m = day.m, d = day.d, title = rest or line, time = leadTime }
                end
            end
        end
    end
    return list, first, last
end

-- "Dec 14-19", "Dec 28 - Jan 3".
local function DateRange(a, b)
    if not a then return "" end
    if not b or (a.y == b.y and a.m == b.m and a.d == b.d) then return MONTH_SHORT[a.m] .. " " .. a.d end
    if a.y == b.y and a.m == b.m then return string.format("%s %d-%d", MONTH_SHORT[a.m], a.d, b.d) end
    return string.format("%s %d - %s %d", MONTH_SHORT[a.m], a.d, MONTH_SHORT[b.m], b.d)
end

-- Builds the mail. events/first/last from ParseCalendar; tpl = the guild's template;
-- weekOnly keeps today and the 7 days after it (the same weekday next week included).
-- notes = this week's lines for the top ("Special: ..."), guildName fills {guild}.
-- Returns subject, body, the number of events in it.
function Events.MailText(events, tpl, today, weekOnly, notes, guildName, pastedFirst, pastedLast, trader)
    tpl = tpl or DEFAULT_TEMPLATE
    local from = DayNumber(today.y, today.m, today.d)
    local kept, lo, hi = {}, nil, nil
    local order = {}   -- paste order: events on one day stay in the order sesh lists them
    for i, ev in ipairs(events) do
        local n = DayNumber(ev.y, ev.m, ev.d)
        order[ev] = i
        if not weekOnly or (n >= from and n <= from + 7) then
            kept[#kept + 1] = ev
            if not lo or n < lo.n then lo = { n = n, y = ev.y, m = ev.m, d = ev.d } end
            if not hi or n > hi.n then hi = { n = n, y = ev.y, m = ev.m, d = ev.d } end
        end
    end
    table.sort(kept, function(a, b)
        local na, nb = DayNumber(a.y, a.m, a.d), DayNumber(b.y, b.m, b.d)
        if na ~= nb then return na < nb end
        return order[a] < order[b]
    end)
    local headHex, noteHex, iconCode = MailLook(tpl)
    local function Color(hex, text)
        if not hex or text == "" then return text end
        return "|c" .. hex .. text .. "|r"
    end
    local zone = Trim(tpl.zone)
    local byDay = tpl.layout ~= "line"   -- every look but One line per event says the time zone once, at the end
    local parts = {}

    -- The heading, with the calendar icon.
    local heading = Trim((tpl.heading or ""):gsub("{guild}", function() return guildName or "" end))
    heading = Trim(heading:gsub("%[%s*:%s*", "[ "))   -- "{guild}: " with no guild name
    if heading ~= "" then
        parts[#parts + 1] = (iconCode and (iconCode .. " ") or "") .. Color(headHex, heading)
    end
    if tpl.trader == "show" and trader and trader ~= "" then
        parts[#parts + 1] = Color(noteHex, GetString(SI_FURYSGUILDTOOLSET_TRADER)) .. " " .. trader
    end

    -- This week's notes, each its own paragraph; "Label: text" gets a colored label.
    for line in (tostring(notes or "") .. "\n"):gmatch("([^\n]*)\n") do
        line = Trim(line)
        if line ~= "" then
            local label, rest = line:match("^([^:]+):%s*(.*)$")
            if label and #label <= 20 then
                parts[#parts + 1] = Color(noteHex, label .. ":") .. (rest ~= "" and (" " .. rest) or "")
            else
                parts[#parts + 1] = line
            end
        end
    end

    -- The events, a day at a time: every day from the first to the last with "No events" on
    -- the empty ones, or only the days that have events.
    local days, byNumber = {}, {}
    for _, ev in ipairs(kept) do
        local n = DayNumber(ev.y, ev.m, ev.d)
        if not byNumber[n] then
            byNumber[n] = { n = n, y = ev.y, m = ev.m, d = ev.d, events = {} }
            days[#days + 1] = byNumber[n]
        end
        table.insert(byNumber[n].events, ev)
    end
    if tpl.emptyDays == "show" and lo then
        -- 2026.12.13.09 (Albert: "No events just skips empty days like Skip does"): show every day
        -- the paste covers (the sesh calendar's day numbers, Dec 14-19), not only the days between
        -- the first and the last event; with Show: Next 7 days, only the ones in that week.
        local a, b = lo, hi
        if pastedFirst and pastedLast then
            local pf = DayNumber(pastedFirst.y, pastedFirst.m, pastedFirst.d)
            local pl = DayNumber(pastedLast.y, pastedLast.m, pastedLast.d)
            local start = pastedFirst
            if weekOnly and pf < from then pf, start = from, today end
            if weekOnly and pl > from + 7 then pl = from + 7 end
            if pf < a.n then a = { n = pf, y = start.y, m = start.m, d = start.d } end
            if pl > b.n then b = { n = pl } end
        end
        lo, hi = a, { n = b.n }
        days = {}
        local y, m, d = a.y, a.m, a.d
        for n = a.n, b.n do
            days[#days + 1] = byNumber[n] or { n = n, y = y, m = m, d = d, events = {} }
            hi = { n = n, y = y, m = m, d = d }
            d = d + 1
            if d > DaysIn(y, m) then d = 1; y, m = NextMonth(y, m) end
        end
    end
    local layout = tpl.layout or "day"
    local function DayName(day, long)
        local w = WeekdayOf(day.y, day.m, day.d) + 1
        return string.format("%s %s %d", long and DAY_LONG[w] or DAY_SHORT[w], MONTH_SHORT[day.m], day.d)
    end
    local function TimeTitle(ev, gap) return (ev.time and (ev.time .. gap) or "") .. ev.title end
    if layout == "line" then
        local lines = {}
        for _, day in ipairs(days) do
            for _, ev in ipairs(day.events) do
                local when = DayName(day)
                if ev.time then when = when .. ", " .. ev.time .. (zone ~= "" and (" " .. zone) or "") end
                lines[#lines + 1] = Color(headHex, when) .. " - " .. ev.title
            end
            if #day.events == 0 then lines[#lines + 1] = Color(headHex, DayName(day)) .. " - " .. NO_EVENTS end
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    elseif layout == "timefirst" then
        local lines = {}
        for _, day in ipairs(days) do
            for _, ev in ipairs(day.events) do
                lines[#lines + 1] = Color(headHex, ev.time or "--") .. "  -  " .. DayName(day) .. "  -  " .. ev.title
            end
            if #day.events == 0 then lines[#lines + 1] = Color(headHex, "--") .. "  -  " .. DayName(day) .. "  -  " .. NO_EVENTS end
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    elseif layout == "compact" then
        local lines = {}
        for _, day in ipairs(days) do
            local list = {}
            for _, ev in ipairs(day.events) do list[#list + 1] = TimeTitle(ev, " ") end
            lines[#lines + 1] = Color(headHex, DayName(day) .. ":") .. " " .. (#list > 0 and table.concat(list, " / ") or NO_EVENTS)
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    elseif layout == "agenda" then
        local lines = {}
        for _, day in ipairs(days) do
            lines[#lines + 1] = Color(headHex, DayName(day, true))
            for _, ev in ipairs(day.events) do lines[#lines + 1] = "   \194\187 " .. TimeTitle(ev, "  ") end
            if #day.events == 0 then lines[#lines + 1] = "   \194\187 " .. NO_EVENTS end
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    else   -- day, banner: a block per day
        for _, day in ipairs(days) do
            local w = WeekdayOf(day.y, day.m, day.d) + 1
            local head = string.format("%s, %s %d", DAY_LONG[w], MONTH_SHORT[day.m], day.d)
            head = layout == "banner" and ("== " .. head:upper() .. " ==") or ("[" .. head .. "]")
            local block = { Color(headHex, head) }
            for _, ev in ipairs(day.events) do block[#block + 1] = TimeTitle(ev, " - ") end
            if #day.events == 0 then block[#block + 1] = NO_EVENTS end
            parts[#parts + 1] = table.concat(block, "\n")
        end
    end

    -- The last lines, dimmed. By day the time zone is said once here instead of on each time.
    local invite = Trim(tpl.invite)
    local foot = {}
    if byDay and zone ~= "" and #kept > 0 then foot[1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TIMES_ARE_ZONE), zone) end
    for line in (tostring(tpl.foot or "") .. "\n"):gmatch("([^\n]*)\n") do
        if not (line:find("{invite}", 1, true) and invite == "") then
            foot[#foot + 1] = (line:gsub("{invite}", function() return invite end))
        end
    end
    local footText = Trim(table.concat(foot, "\n"))
    if footText ~= "" then parts[#parts + 1] = (headHex or noteHex) and ("|c" .. MAIL_DIM .. footText .. "|r") or footText end

    local dates = DateRange(lo, hi)
    local subject = Trim((tpl.subject or ""):gsub("{dates}", dates))
    subject = Trim(subject:gsub("%(%s*%)", ""))
    -- A colored subject only when the codes still fit the game's subject limit.
    if headHex and subject ~= "" and ZoUTF8StringLength(subject) + 10 <= MAIL_MAX_SUBJECT_CHARACTERS then
        subject = "|c" .. headHex .. subject .. "|r"
    end
    return subject, table.concat(parts, "\n\n"), #kept
end

-- Saved settings ------------------------------------------------------------------------------

function Events:MailSV()
    local sv = self.sv
    sv.mail = sv.mail or {}
    local m = sv.mail
    m.ranks = m.ranks or {}
    m.tpl = m.tpl or {}
    m.remind = m.remind or {}
    m.sent = m.sent or {}
    m.handled = m.handled or {}
    m.later = m.later or {}
    if m.week == nil then m.week = true end
    return m
end


local function CanMail(guildId)
    return guildId ~= nil and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SEND_DELETE_GUILD_MAILER)
end

-- The guild picked for the mail: the saved one while you're still in it, else the first guild
-- where you may send guild mail, else your first guild.
function Events:MailGuild()
    local m = self:MailSV()
    local ids = U.GetGuildIds()
    for _, id in ipairs(ids) do if id == m.guild then return id end end
    for _, id in ipairs(ids) do if CanMail(id) then return id end end
    return ids[1]
end

function Events:MailTemplate(guildId)
    local m = self:MailSV()
    local key = tostring(guildId or 0)
    local t = m.tpl[key]
    if not t then
        t = {}
        m.tpl[key] = t
    end
    for k, v in pairs(DEFAULT_TEMPLATE) do if t[k] == nil then t[k] = v end end
    return t
end

function Events:MailReminder(guildId)
    local m = self:MailSV()
    local key = tostring(guildId or 0)
    local r = m.remind[key]
    if not r then
        r = { rep = "off", wday = 0, mday = 1, hour = 18 }
        m.remind[key] = r
    end
    return r
end

-- Today's date where you are.
local function Today(now)
    local t = os.date("*t", now or GetTimeStamp())
    return { y = t.year, m = t.month, d = t.day }
end
Events.MailToday = Today

-- Ranks -----------------------------------------------------------------------------------------

function Events:RankChoices(guildId)
    local list = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS) } }
    if not guildId then return list end
    for i = 1, GetNumGuildRanks(guildId) do
        list[#list + 1] = { id = GetGuildRankId(guildId, i), label = GetFinalGuildRankName(guildId, i) }
    end
    return list
end

-- The saved rank pick for a guild: "all" or a set { [rankId] = true } (ranks no longer there drop out).
function Events:MailRanks(guildId)
    local m = self:MailSV()
    local value = m.ranks[tostring(guildId or 0)] or "all"
    return GT.Theme.CleanPick(self:RankChoices(guildId), value, "all")
end

-- The rank ids to send to (none = all ranks, as the game's own window does) and their names.
function Events:MailRankIds(guildId)
    local value = self:MailRanks(guildId)
    if type(value) ~= "table" then return {}, GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS_2) end
    local ids, names = {}, {}
    for _, c in ipairs(self:RankChoices(guildId)) do
        if c.id ~= "all" and value[c.id] then
            ids[#ids + 1] = c.id
            names[#names + 1] = c.label
        end
    end
    return ids, table.concat(names, ", ")
end

-- The last weekly mail ----------------------------------------------------------------------------

local function IsMe(sender)
    if not sender or sender == "" then return false end
    local me = GetDisplayName()
    return sender == me or ZO_FormatUserFacingDisplayName(sender) == ZO_FormatUserFacingDisplayName(me)
end

-- The Toolset's last weekly mail in this guild, if it is still there: by its saved id, or (when
-- the id wasn't known yet) a mail from you with the same subject. Never any other mail.
function Events:OldMail(guildId)
    local sent = self:MailSV().sent[tostring(guildId or 0)]
    if not sent then return nil end
    if sent.id then
        local id = StringToId64(sent.id)
        if IsValidGuildMail(id) then return id end
    end
    local found
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, subject, _, _, _, _, sender = GetGuildMailItemInfo(id)
        if IsMe(sender) and subject == sent.subject then found = id end
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    return found
end

-- Finds the mail just sent (yours, same subject and text, newest) and keeps its id.
function Events:RememberSentMail(guildId)
    local sent = self:MailSV().sent[tostring(guildId or 0)]
    if not sent or sent.id then return end
    local best, bestAge
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, subject, body, _, _, age, sender = GetGuildMailItemInfo(id)
        if IsMe(sender) and subject == sent.subject and body == sent.body and (not bestAge or age < bestAge) then
            best, bestAge = id, age
        end
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    if best then
        sent.id = Id64ToString(best)
        EVENT_MANAGER:UnregisterForEvent(UPDATE_EVENT, EVENT_GUILD_MAIL_UPDATE)
    end
end

-- Sending -----------------------------------------------------------------------------------------

local function ResultText(result)
    local text = GetString("SI_GUILDMAILERRESULT", result)
    if text == "" then text = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_SAID_NO_RESULT), tostring(result)) end
    return text
end

function Events:MailProblem(guildId, subject, body)
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    if not CanMail(guildId) then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_DON_T_HAVE_THE_GUILD), U.GuildName(guildId))
    end
    if Trim(subject) == "" and Trim(body) == "" then return GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_IS_EMPTY_PASTE_THE) end
    if ZoUTF8StringLength(subject) > MAIL_MAX_SUBJECT_CHARACTERS then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_SUBJECT_IS_TOO_LONG_OF), ZoUTF8StringLength(subject), MAIL_MAX_SUBJECT_CHARACTERS)
    end
    if ZoUTF8StringLength(body) > MAIL_MAX_BODY_CHARACTERS then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_IS_TOO_LONG_OF), ZoUTF8StringLength(body), MAIL_MAX_BODY_CHARACTERS)
    end
    if self.mailBusy then return GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S) end
    -- 2026.12.21.08: not a second copy of a mail that went out without an answer from the game.
    if GT.GuildMail:AlreadyOut(guildId, subject, body, self:OldMail(guildId)) then
        return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_ALREADY_OUT), U.GuildName(guildId))
    end
    return nil
end

function Events:AskSendMail()
    local guildId = self:MailGuild()
    local m = self:MailSV()
    local subject, body = m.subject or "", m.body or ""
    local problem = self:MailProblem(guildId, subject, body)
    if problem then U.Print(problem) return end
    local _, rankNames = self:MailRankIds(guildId)
    local old = self:OldMail(guildId)
    local sent = m.sent[tostring(guildId)]
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_TO_SUBJECT), U.GuildName(guildId), rankNames, subject, body)
    if old and sent then
        text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_THE_LAST_WEEKLY_MAIL_SENT_IS), GT.Theme.OsDate("%b %d", sent.at):gsub(" 0", " "))
    elseif GetNumActiveGuildMailsForGuild(guildId) >= MAX_GUILD_MAIL_PER_GUILD then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ALREADY_HAS_GUILD_MAILS_THE_MOST), U.GuildName(guildId), MAX_GUILD_MAIL_PER_GUILD)
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SEND_GUILD_MAIL), text, GetString(SI_FURYSGUILDTOOLSET_SEND), function() self:SendMail(guildId, subject, body) end)
end

function Events:MailDone(text)
    self.mailBusy = nil
    EVENT_MANAGER:UnregisterForEvent(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT)
    EVENT_MANAGER:UnregisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT)
    if text then U.Print(text) end
    self.mailStatus = text
    GT.Report:RefreshIfShown()
end

function Events:SendMail(guildId, subject, body)
    if self:MailProblem(guildId, subject, body) then return end
    local job = { guildId = guildId, subject = subject, body = body }
    self.mailBusy = job
    zo_callLater(function()
        if self.mailBusy == job then self:MailDone(GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT)) end
    end, ANSWER_WAIT_MS)
    local old = self:OldMail(guildId)
    if old then
        EVENT_MANAGER:RegisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT, function(_, result)
            EVENT_MANAGER:UnregisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT)
            if self.mailBusy ~= job then return end
            if result == GUILD_MAIL_RESULT_SUCCESS then
                job.deleted = true
                self:MailSV().sent[tostring(guildId)] = nil
            else
                U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_DELETE_LAST_WEEK_S), ResultText(result))
            end
            self:SendMailNow(job)
        end)
        RequestDeleteGuildMail(old)
    else
        self:SendMailNow(job)
    end
end

function Events:SendMailNow(job)
    local rankIds, rankNames = self:MailRankIds(job.guildId)
    EVENT_MANAGER:RegisterForEvent(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT, function(_, result)
        if self.mailBusy ~= job then return end
        if result == GUILD_MAIL_RESULT_SUCCESS then
            local key = tostring(job.guildId)
            local m = self:MailSV()
            m.sent[key] = { subject = job.subject, body = job.body, at = GetTimeStamp() }
            m.handled[key] = GetTimeStamp()   -- the reminder for this week is done
            m.later[key] = nil
            self:RememberSentMail(job.guildId)
            if not m.sent[key].id then
                EVENT_MANAGER:UnregisterForEvent(UPDATE_EVENT, EVENT_GUILD_MAIL_UPDATE)   -- an older one for another guild would block this one
                EVENT_MANAGER:RegisterForEvent(UPDATE_EVENT, EVENT_GUILD_MAIL_UPDATE, function() self:RememberSentMail(job.guildId) end)
            end
            self:MailDone(string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_SENT_TO), U.GuildName(job.guildId), rankNames,
                job.deleted and (GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_S_MAIL_DELETED)) or ""))
        else
            self:MailDone(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_SENT) .. ResultText(result))
        end
    end)
    RequestSendGuildMail(job.guildId, job.subject, job.body, unpack(rankIds))
end

-- The tab -----------------------------------------------------------------------------------------

function Events:MailFooter()
    local m = self:MailSV()
    local guildId = self:MailGuild()
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do
        local name = U.GuildName(id)
        guilds[#guilds + 1] = { id = id, label = name, text = CanMail(id) and name or ("|c" .. GT.Theme.HEX.MUTED .. string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_NO_GUILD_MAIL_PERMISSION), name)) }
    end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    local footer = {}
    if #guilds > 0 then
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), guilds, guildId,
            GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_THAT_GETS_THE_MAIL),
            function(id) m.guild = id; self:MailRefreshPanel() end)
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANKS), self:RankChoices(guildId), self:MailRanks(guildId),
            GetString(SI_FURYSGUILDTOOLSET_WHO_GETS_THE_MAIL_ALL_RANKS),
            function(value) m.ranks[tostring(guildId)] = value end, true)
    end
    footer[#footer + 1] = { label = GetString(SI_LIBFURY_W_CLEAR), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_EMPTIES_THE_PASTE_AND_THE_MAIL),
        fn = function() self:MailClear() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SEND_GUILD_MAIL_2), width = 170, main = true,
        tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SENDS_THE_MAIL),
        fn = function() self:AskSendMail() end }
    return footer
end

function Events:MailSummary()
    local guildId = self:MailGuild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local m = self:MailSV()
    local parts = {}
    if CanMail(guildId) then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_OK_YOU_CAN_SEND_GUILD_MAIL) .. U.GuildName(guildId) .. "."
    else
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_PERMISSION_YOUR_RANK_CAN_T) .. U.GuildName(guildId) .. "."
    end
    local sent = m.sent[tostring(guildId)]
    if sent and self:OldMail(guildId) then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_S_MAIL_SENT_IS), (GT.Theme.OsDate("%b %d", sent.at):gsub(" 0", " ")))
    end
    parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAILS_OF), GetNumActiveGuildMailsForGuild(guildId), MAX_GUILD_MAIL_PER_GUILD)
    if self.mailBusy then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SENDING) end
    return table.concat(parts, "  ")
end

function Events:MailExportLines()
    local m = self:MailSV()
    local lines = { m.subject or "" }
    for line in (tostring(m.body or "") .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    return lines
end

function Events:MailClear()
    local m = self:MailSV()
    m.paste, m.subject, m.body, m.notes = "", "", "", ""
    self:MailFillBoxes()
    GT.Report:RefreshIfShown()
end

-- quiet: written as you type or paste (2026.12.13.10), so no "No events found" line.
function Events:MailRead(quiet)
    local m = self:MailSV()
    local ui = self.mailUI
    if ui and ui.done then m.paste = ui.paste:GetText() end
    local today = Today()
    local events, pastedFirst, pastedLast = Events.ParseCalendar(m.paste or "", today)
    if #events == 0 then
        if quiet then return end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS_FOUND_IN_THE_PASTE))
        return
    end
    local guildId = self:MailGuild()
    local subject, body, count = Events.MailText(events, self:MailTemplate(guildId), today, m.week, m.notes, guildId and U.GuildName(guildId),
        pastedFirst, pastedLast, self:MailTraderText(guildId))
    m.subject, m.body = subject, body
    self:MailFillBoxes()
    if count == 0 and not quiet then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NONE_OF_THE_EVENTS_READ_ARE), #events)
    end
    GT.Report:RefreshIfShown()
end

-- The panel ---------------------------------------------------------------------------------------

local function Label(name, parent, text, font, color)
    local T = GT.Theme
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T.FONT_BODY)
    label:SetText(text or "")
    T.Paint(label, color or T.TEXT)
    return label
end

local function EditBox(name, parent, multi, maxChars, tip)
    local T = GT.Theme
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, multi and "ZO_MultiLineEditBackdrop_Keyboard" or "ZO_SingleLineEditBackdrop_Keyboard")
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Box", back, multi and "ZO_DefaultEditMultiLineForBackdrop" or "ZO_DefaultEditForBackdrop")
    edit:SetMaxInputChars(maxChars)
    if multi then
        edit:SetMultiLine(true)
        edit:SetNewLineEnabled(true)
    else
        edit:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    end
    edit:SetHandler("OnEscape", function(control) control:LoseFocus() end)
    T.SkinEdit(back, edit)
    if tip then GT.Report.SetTip(back, tip) end
    return back, edit
end

local function HourChoices()
    local list = {}
    for h = 0, 23 do
        local h12 = h % 12
        if h12 == 0 then h12 = 12 end
        list[#list + 1] = { id = h, label = string.format("%d %s", h12, h < 12 and "AM" or "PM") }
    end
    return list
end

local function Ordinal(n)
    local s = "th"
    if n % 100 < 11 or n % 100 > 13 then
        local last = n % 10
        if last == 1 then s = "st" elseif last == 2 then s = "nd" elseif last == 3 then s = "rd" end
    end
    return n .. s
end

function Events:BuildMailPanel(parent)
    local T = GT.Theme
    -- 2026.12.13.02: the root was "FurysGuildToolset_EventsMail", so its "$(parent)Template" button
    -- clashed with the template window FurysGuildToolset_EventsMailTemplate. Built once only:
    -- self.mailUI is set before anything else, and ui.done only at the end, so a build that
    -- fails part way is never retried (that retry made the same error over and over).
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_EventsMailPanel", parent, CT_CONTROL)
    local ui = { root = root }
    self.mailUI = ui
    local LEFT_W = 430

    -- Left: 1. the paste.
    ui.pasteHead = Label("$(parent)PasteHead", root, GetString(SI_FURYSGUILDTOOLSET_N1_PASTE_THE_SESH_CALENDAR), T.FONT_HEADER, T.BLUE)
    ui.pasteHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local pasteHint = Label("$(parent)PasteHint", root, "Ctrl+V", T.FONT_SMALL, T.MUTED)
    pasteHint:SetAnchor(BOTTOMRIGHT, ui.pasteHead, BOTTOMLEFT, LEFT_W, 0)
    ui.pasteBack, ui.paste = EditBox("$(parent)Paste", root, true, MAX_PASTE,
        GetString(SI_FURYSGUILDTOOLSET_ON_THE_SESH_CALENDAR_PAGE_SELECT))
    ui.pasteBack:SetAnchor(TOPLEFT, ui.pasteHead, BOTTOMLEFT, 0, 6)
    ui.pasteBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMLEFT, LEFT_W, -262)
    -- 2026.12.13.10 (Albert: friendlier): no Read paste button; a changed paste or note writes the
    -- mail half a second later. Only a real change: filling the boxes from the saved text doesn't.
    local function Changed(field, text)
        local m = self:MailSV()
        if (m[field] or "") == text then return end
        m[field] = text
        EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_EventsMailRead")
        EVENT_MANAGER:RegisterForUpdate("FurysGuildToolset_EventsMailRead", 500, function()
            EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_EventsMailRead")
            self:MailRead(true)
        end)
    end
    ui.paste:SetHandler("OnTextChanged", function(control) Changed("paste", control:GetText()) end)

    ui.show = T.DropDown("$(parent)Show", root)
    ui.show:SetAnchor(TOPLEFT, ui.pasteBack, BOTTOMLEFT, 0, 8)

    -- Left: this week's notes for the top of the mail (2026.12.13.04).
    ui.notesHead = Label("$(parent)NotesHead", root, GetString(SI_FURYSGUILDTOOLSET_NOTES_AT_THE_TOP), T.FONT_BODY, T.SUB)
    ui.notesHead:SetAnchor(TOPLEFT, ui.show, BOTTOMLEFT, 0, 12)
    local notesHint = Label("$(parent)NotesHint", root, GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_ONLY_ONE_PER_LINE), T.FONT_SMALL, T.MUTED)
    notesHint:SetAnchor(BOTTOMRIGHT, ui.notesHead, BOTTOMLEFT, LEFT_W, 0)
    ui.notesBack, ui.notes = EditBox("$(parent)Notes", root, true, 400,
        GetString(SI_FURYSGUILDTOOLSET_LINES_FOR_THE_TOP_OF_THIS))
    ui.notesBack:SetHeight(64)
    ui.notesBack:SetAnchor(TOPLEFT, ui.notesHead, BOTTOMLEFT, 0, 4)
    ui.notesBack:SetAnchor(TOPRIGHT, ui.notesHead, BOTTOMLEFT, LEFT_W, 4)
    ui.notes:SetHandler("OnTextChanged", function(control) Changed("notes", control:GetText()) end)

    -- Left: 3. the reminder.
    ui.remindHead = Label("$(parent)RemindHead", root, GetString(SI_FURYSGUILDTOOLSET_N3_REMINDER), T.FONT_HEADER, T.BLUE)
    ui.remindHead:SetAnchor(TOPLEFT, ui.notesBack, BOTTOMLEFT, 0, 14)
    local remindHint = Label("$(parent)RemindHint", root, GetString(SI_FURYSGUILDTOOLSET_A_POP_UP_ONLY_NEVER_SENDS), T.FONT_SMALL, T.MUTED)
    remindHint:SetAnchor(BOTTOMRIGHT, ui.remindHead, BOTTOMLEFT, LEFT_W, 0)
    ui.rep = T.DropDown("$(parent)Repeat", root)
    ui.rep:SetAnchor(TOPLEFT, ui.remindHead, BOTTOMLEFT, 0, 8)
    ui.day = T.DropDown("$(parent)Day", root)
    ui.day:SetAnchor(TOPLEFT, ui.rep, BOTTOMLEFT, 0, 6)
    ui.hour = T.DropDown("$(parent)Hour", root)
    ui.hour:SetAnchor(LEFT, ui.day, RIGHT, 8, 0)

    -- Right: 2. the mail.
    ui.mailHead = Label("$(parent)MailHead", root, GetString(SI_FURYSGUILDTOOLSET_N2_THE_GUILD_MAIL), T.FONT_HEADER, T.BLUE)
    ui.mailHead:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 0)
    ui.count = Label("$(parent)Count", root, "", T.FONT_SMALL, T.SUB)
    ui.count:SetAnchor(BOTTOMRIGHT, root, TOPRIGHT, 0, ui.mailHead:GetTextHeight())
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", root, false, MAIL_MAX_SUBJECT_CHARACTERS,
        GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT_FILLED_FROM))
    ui.subjectBack:SetHeight(30)
    ui.subjectBack:SetAnchor(TOPLEFT, ui.mailHead, BOTTOMLEFT, 0, 6)
    ui.subjectBack:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, ui.mailHead:GetTextHeight() + 6)
    ui.subject:SetHandler("OnTextChanged", function(control) self:MailSV().subject = control:GetText() end)
    ui.bodyBack, ui.body = EditBox("$(parent)Body", root, true, BODY_BOX_CHARS,
        string.format(GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_AS_IT_WILL_GO_OUT_HOLDS), MAIL_MAX_BODY_CHARACTERS))
    ui.bodyBack:SetAnchor(TOPLEFT, ui.subjectBack, BOTTOMLEFT, 0, 8)
    ui.bodyBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -40)
    ui.body:SetHandler("OnTextChanged", function(control)
        self:MailSV().body = control:GetText()
        self:MailCount()
    end)
    ui.tplNote = Label("$(parent)TplNote", root, "", T.FONT_SMALL, T.MUTED)
    ui.tplNote:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, LEFT_W + 24, -6)
    ui.tplButton = T.Button("$(parent)Template", root, GetString(SI_FURYSGUILDTOOLSET_EDIT_TEMPLATE), function() self:OpenMailTemplate() end,
        GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_TEMPLATE_FOR_THIS_GUILD))
    ui.tplButton:SetDimensions(150, 28)
    ui.tplButton:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -2)
    ui.preview = T.Button("$(parent)Preview", root, GetString(SI_FURYSGUILDTOOLSET_PREVIEW), function() self:MailPreview() end,
        GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_MAIL_WITH_ITS_COLORS))
    ui.preview:SetDimensions(120, 28)
    ui.preview:SetAnchor(RIGHT, ui.tplButton, LEFT, -10, 0)

    ui.done = true
    return ui
end

function Events:MailCount()
    local ui = self.mailUI
    if not (ui and ui.done) then return end
    local n = ZoUTF8StringLength(ui.body:GetText())
    if n > MAIL_MAX_BODY_CHARACTERS then
        ui.count:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_X_TOO_LONG), n, MAIL_MAX_BODY_CHARACTERS))
    else
        ui.count:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_OK_2), n, MAIL_MAX_BODY_CHARACTERS))
    end
end

-- The mail as the game will show it: a pop-up label shows the colors and the icon.
function Events:MailPreview()
    local m = self:MailSV()
    if Trim(m.body) == "" then U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_PREVIEW_YET_PASTE_THE)) return end
    GT.Theme.Confirm(Trim(m.subject) ~= "" and ((m.subject or "") .. "|r") or GetString(SI_FURYSGUILDTOOLSET_PREVIEW), (m.body or "") .. "|r", GetString(SI_FURYSGUILDTOOLSET_SEND_2), function() self:AskSendMail() end)   -- 2026.12.13.08: Cancel closes; one Close button was a twin of Cancel
end

function Events:MailFillBoxes()
    local ui = self.mailUI
    if not (ui and ui.done) then return end
    local m = self:MailSV()
    if ui.paste:GetText() ~= (m.paste or "") then ui.paste:SetText(m.paste or "") end
    if ui.notes:GetText() ~= (m.notes or "") then ui.notes:SetText(m.notes or "") end
    if ui.subject:GetText() ~= (m.subject or "") then ui.subject:SetText(m.subject or "") end
    if ui.body:GetText() ~= (m.body or "") then ui.body:SetText(m.body or "") end
    self:MailCount()
end

function Events:MailRefreshPanel()
    local ui = self.mailUI
    if not (ui and ui.done) then return end
    local T = GT.Theme
    local m = self:MailSV()
    local guildId = self:MailGuild()
    T.SetDrop(ui.show, { prefix = GetString(SI_LIBFURY_W_SHOW), value = m.week and "week" or "all",
        choices = { { id = "week", label = GetString(SI_FURYSGUILDTOOLSET_NEXT_7_DAYS) }, { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_PASTED) } },
        tip = GetString(SI_FURYSGUILDTOOLSET_NEXT_7_DAYS_ONLY_EVENTS_FROM),
        onPick = function(id) m.week = (id == "week"); self:MailRead(true); self:MailRefreshPanel() end })

    local r = self:MailReminder(guildId)
    local function Changed()
        m.handled[tostring(guildId)] = GetTimeStamp()   -- a new reminder starts with the next due time
        m.later[tostring(guildId)] = nil
        self:RegisterMailReminder()
        self:MailRefreshPanel()
    end
    T.SetDrop(ui.rep, { prefix = GetString(SI_FURYSGUILDTOOLSET_REPEAT), value = r.rep, min = 200,
        choices = { { id = "off", label = GetString(SI_FURYSGUILDTOOLSET_OFF_3) }, { id = "week", label = GetString(SI_FURYSGUILDTOOLSET_EVERY_WEEK) }, { id = "month", label = GetString(SI_FURYSGUILDTOOLSET_EVERY_MONTH) } },
        tip = GetString(SI_FURYSGUILDTOOLSET_A_POP_UP_THAT_REMINDS_YOU),
        onPick = function(id) r.rep = id; Changed() end })
    local dayChoices, dayValue = {}
    if r.rep == "month" then
        for d = 1, 28 do dayChoices[#dayChoices + 1] = { id = d, label = Ordinal(d) } end
        dayChoices[#dayChoices + 1] = { id = 0, label = GetString(SI_FURYSGUILDTOOLSET_LAST_DAY) }
        dayValue = r.mday
    else
        for d = 0, 6 do dayChoices[#dayChoices + 1] = { id = d, label = DAY_LONG[d + 1] } end
        dayValue = r.wday
    end
    T.SetDrop(ui.day, { prefix = GetString(SI_FURYSGUILDTOOLSET_ON_3), value = dayValue, choices = dayChoices, allId = false, min = 200,
        tip = r.rep == "month" and (GetString(SI_FURYSGUILDTOOLSET_THE_DATE_EACH_MONTH_THE_28TH)) or GetString(SI_FURYSGUILDTOOLSET_THE_DAY_EACH_WEEK),
        onPick = function(id)
            if r.rep == "month" then r.mday = id else r.wday = id end
            Changed()
        end })
    T.SetDrop(ui.hour, { prefix = GetString(SI_FURYSGUILDTOOLSET_AT), value = r.hour, choices = HourChoices(), allId = false, min = 120,
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_TIME_YOUR_OWN_CLOCK_IF),
        onPick = function(id) r.hour = id; Changed() end })
    ui.day:SetHidden(r.rep == "off")
    ui.hour:SetHidden(r.rep == "off")
    ui.tplNote:SetText(GetString(SI_FURYSGUILDTOOLSET_BUILT_FROM_THE_MAIL_TEMPLATE_FOR) .. (guildId and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD)))
    self:MailFillBoxes()
end

-- Called by the Communications tab (Crier.lua): its Guild mail section shows this panel.
function Events:MailPanelShown(shown, area)
    if not shown then
        if self.mailUI then self.mailUI.root:SetHidden(true) end
        return false
    end
    local ui = self.mailUI or self:BuildMailPanel(area:GetParent())
    if not ui.done then ui.root:SetHidden(true) return false end   -- a failed build: show the list
    ui.root:ClearAnchors()
    ui.root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    ui.root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    ui.root:SetHidden(false)
    self:MailRefreshPanel()
    return true
end

-- The template window -----------------------------------------------------------------------------

function Events:MailTemplateWindow()
    if self.tplUI then return self.tplUI end
    local T = GT.Theme
    local win = FurysGuildToolset_EventsMailTemplate
    SCENE_MANAGER:RegisterTopLevel(win, false)
    local ui = { win = win }
    local X, LABEL_W, W = 16, 130, 660
    local function Row(name, text, anchorTo, gap)
        local label = Label("$(parent)" .. name .. "Label", win, text, T.FONT_BODY, T.SUB)
        label:SetWidth(LABEL_W)
        if anchorTo then
            label:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 0, gap or 12)
        else
            label:SetAnchor(TOPLEFT, win, TOPLEFT, X, 54)
        end
        return label
    end
    local subjectLabel = Row("Subject", GetString(SI_FURYSGUILDTOOLSET_SUBJECT_2))
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", win, false, MAIL_MAX_SUBJECT_CHARACTERS,
        GetString(SI_FURYSGUILDTOOLSET_DATES_BECOMES_THE_WEEK_S_DATES))
    ui.subjectBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.subjectBack:SetAnchor(LEFT, subjectLabel, RIGHT, 0, 0)
    local zoneLabel = Row("Zone", GetString(SI_FURYSGUILDTOOLSET_TIME_ZONE), subjectLabel, 20)
    ui.zone = T.DropDown("$(parent)ZoneDrop", win)
    ui.zone:SetAnchor(LEFT, zoneLabel, RIGHT, 0, 0)
    ui.trader = T.DropDown("$(parent)TraderDrop", win)
    ui.trader:SetAnchor(LEFT, ui.zone, RIGHT, 8, 0)
    local footLabel = Row("Foot", GetString(SI_FURYSGUILDTOOLSET_LAST_LINES), zoneLabel, 20)
    ui.footBack, ui.foot = EditBox("$(parent)Foot", win, true, 400,
        GetString(SI_FURYSGUILDTOOLSET_THE_LINES_AT_THE_END_OF))
    ui.footBack:SetDimensions(W - 2 * X - LABEL_W, 70)
    ui.footBack:SetAnchor(TOPLEFT, footLabel, TOPRIGHT, 0, -4)
    local inviteLabel = Row("Invite", GetString(SI_FURYSGUILDTOOLSET_DISCORD_INVITE), footLabel, 62)
    ui.inviteBack, ui.invite = EditBox("$(parent)Invite", win, false, 100,
        GetString(SI_FURYSGUILDTOOLSET_YOUR_DISCORD_INVITE_LIKE_DISCORD_GG))
    ui.inviteBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.inviteBack:SetAnchor(LEFT, inviteLabel, RIGHT, 0, 0)
    -- 2026.12.13.04: the look of the mail.
    local headingLabel = Row("Heading", GetString(SI_FURYSGUILDTOOLSET_HEADING_LINE), inviteLabel, 20)
    ui.headingBack, ui.heading = EditBox("$(parent)Heading", win, false, 80,
        GetString(SI_FURYSGUILDTOOLSET_THE_FIRST_LINE_OF_THE_MAIL))
    ui.headingBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.headingBack:SetAnchor(LEFT, headingLabel, RIGHT, 0, 0)
    local lookLabel = Row("Look", GetString(SI_LIBFURY_W_LOOK), headingLabel, 20)
    ui.layout = T.DropDown("$(parent)LayoutDrop", win)
    ui.layout:SetAnchor(LEFT, lookLabel, RIGHT, 0, 0)
    ui.empty = T.DropDown("$(parent)EmptyDrop", win)
    ui.empty:SetAnchor(LEFT, ui.layout, RIGHT, 8, 0)
    -- 2026.12.13.06: heading color + note color, icon + icon size.
    local colorsLabel = Row("Colors", GetString(SI_FURYSGUILDTOOLSET_COLORS), lookLabel, 20)
    ui.headColor = T.DropDown("$(parent)HeadColorDrop", win)
    ui.headColor:SetAnchor(LEFT, colorsLabel, RIGHT, 0, 0)
    ui.noteColor = T.DropDown("$(parent)NoteColorDrop", win)
    ui.noteColor:SetAnchor(LEFT, ui.headColor, RIGHT, 8, 0)
    local iconLabel = Row("Icon", GetString(SI_FURYSGUILDTOOLSET_ICON), colorsLabel, 20)
    ui.icon = T.DropDown("$(parent)IconDrop", win)
    ui.icon:SetAnchor(LEFT, iconLabel, RIGHT, 0, 0)
    ui.iconSize = T.DropDown("$(parent)IconSizeDrop", win)
    ui.iconSize:SetAnchor(LEFT, ui.icon, RIGHT, 8, 0)
    local hint = Label("$(parent)Hint", win, GetString(SI_FURYSGUILDTOOLSET_DATES_THE_WEEK_S_DATES_GUILD), T.FONT_SMALL, T.MUTED)
    hint:SetWidth(W - 2 * X)
    hint:SetAnchor(TOPLEFT, iconLabel, BOTTOMLEFT, 0, 18)
    ui.save = T.Button("$(parent)Save", win, GetString(SI_SAVE), function() self:SaveMailTemplate() end,
        GetString(SI_FURYSGUILDTOOLSET_SAVES_THE_TEMPLATE_FOR_THIS_GUILD), "main")
    ui.save:SetDimensions(130, 28)
    ui.save:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -X, -14)
    local cancel = T.Button("$(parent)Cancel", win, GetString(SI_CANCEL), function() SCENE_MANAGER:HideTopLevel(win) end, GetString(SI_FURYSGUILDTOOLSET_CLOSE_WITHOUT_SAVING))
    cancel:SetDimensions(120, 28)
    cancel:SetAnchor(RIGHT, ui.save, LEFT, -10, 0)
    self.tplUI = ui
    return ui
end

function Events:OpenMailTemplate()
    local guildId = self:MailGuild()
    local ui = self:MailTemplateWindow()
    local t = self:MailTemplate(guildId)
    ui.guildId = guildId
    ui.zoneValue = t.zone
    FurysGuildToolset_EventsMailTemplateTitle:SetText(GetString(SI_FURYSGUILDTOOLSET_MAIL_TEMPLATE) .. (guildId and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD)))
    ui.subject:SetText(t.subject)
    ui.foot:SetText(t.foot)
    ui.invite:SetText(t.invite)
    ui.heading:SetText(t.heading)
    ui.layoutValue = t.layout
    ui.emptyValue = t.emptyDays or "skip"
    ui.traderValue = t.trader or "off"
    -- Old templates (one Colors choice, icon on/off) open with what they meant.
    ui.headValue = t.headColor or (t.colors == "fury" and "violet") or (t.colors == "none" and "none") or "gold"
    ui.noteValue = t.noteColor or (t.colors == "none" and "none") or "sky"
    ui.iconValue = t.iconId or ((t.icon == false) and "none") or "calendar"
    ui.sizeValue = tonumber(t.iconSize) or 32
    local function ColorChoices(prefix)
        local list = {}
        for _, c in ipairs(PALETTE) do
            list[#list + 1] = { id = c.id, label = prefix .. (c.hex and ("|c" .. c.hex .. c.label .. "|r") or c.label) }
        end
        return list
    end
    local iconChoices = {}
    for _, i in ipairs(MAIL_ICONS) do
        iconChoices[#iconChoices + 1] = { id = i.id, label = i.path and string.format("|t20:20:%s|t %s", i.path, i.label) or i.label }
    end
    local function SetLook()
        local T = GT.Theme
        T.SetDrop(ui.layout, { value = ui.layoutValue, choices = LAYOUT_CHOICES, allId = false, min = 210,
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_THE_EVENTS_ARE_LAID_OUT),
            onPick = function(id) ui.layoutValue = id; SetLook() end })
        T.SetDrop(ui.empty, { value = ui.emptyValue, choices = EMPTY_CHOICES, allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_DAYS_WITH_NO_EVENTS_EVERY_DAY),
            onPick = function(id) ui.emptyValue = id; SetLook() end })
        T.SetDrop(ui.trader, { value = ui.traderValue, choices = TRADER_CHOICES, allId = false, min = 230,
            tip = GetString(SI_FURYSGUILDTOOLSET_A_TRADER_LINE_UNDER_THE_HEADING),
            onPick = function(id) ui.traderValue = id; SetLook() end })
        T.SetDrop(ui.headColor, { value = ui.headValue, choices = ColorChoices(GetString(SI_FURYSGUILDTOOLSET_HEADING)), allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_COLOR_OF_THE_HEADING_LINE),
            onPick = function(id) ui.headValue = id; SetLook() end })
        T.SetDrop(ui.noteColor, { value = ui.noteValue, choices = ColorChoices(GetString(SI_FURYSGUILDTOOLSET_NOTES)), allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_COLOR_OF_A_NOTE_S),
            onPick = function(id) ui.noteValue = id; SetLook() end })
        T.SetDrop(ui.icon, { value = ui.iconValue, choices = iconChoices, allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_PICTURE_IN_FRONT_OF_THE),
            onPick = function(id) ui.iconValue = id; SetLook() end })
        T.SetDrop(ui.iconSize, { value = ui.sizeValue, choices = ICON_SIZES, allId = false, min = 140, prefix = GetString(SI_FURYSGUILDTOOLSET_SIZE),
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_BIG_THE_ICON_IS_DRAWN),
            onPick = function(id) ui.sizeValue = id; SetLook() end })
        ui.iconSize:SetHidden(ui.iconValue == "none")
    end
    SetLook()
    local function SetZone()
        GT.Theme.SetDrop(ui.zone, { value = ui.zoneValue, choices = ZONE_CHOICES, allId = false, min = 180,
            tip = GetString(SI_FURYSGUILDTOOLSET_WRITTEN_AFTER_EACH_TIME_IN_THE),
            onPick = function(id) ui.zoneValue = id; SetZone() end })
    end
    SetZone()
    U.ShowOnTop(ui.win)
end

function Events:SaveMailTemplate()
    local ui = self.tplUI
    if not ui then return end
    local t = self:MailTemplate(ui.guildId)
    t.subject = Trim(ui.subject:GetText())
    t.foot = Trim(ui.foot:GetText())
    t.invite = Trim(ui.invite:GetText())
    t.zone = ui.zoneValue or ""
    t.heading = Trim(ui.heading:GetText())
    t.layout = ui.layoutValue or "day"
    t.emptyDays = ui.emptyValue or "skip"
    t.trader = ui.traderValue or "off"
    t.headColor = ui.headValue or "gold"
    t.noteColor = ui.noteValue or "sky"
    t.iconId = ui.iconValue or "calendar"
    t.iconSize = ui.sizeValue or 32
    SCENE_MANAGER:HideTopLevel(ui.win)
    if Trim(self:MailSV().paste) ~= "" then self:MailRead() end
end

-- This week's trader for the mail, as the game words it ("Zulgozu in Daggerfall"), or nil.
function Events:MailTraderText(guildId)
    if not guildId then return nil end
    local name = GetGuildOwnedKioskInfo(guildId)
    if not name or name == "" then return nil end
    return zo_strformat("<<1>>", name)
end

-- The reminder ------------------------------------------------------------------------------------

-- The last time this reminder came due, at or before `now` (your own clock), or nil when off.
function Events.MailDueTime(r, now)
    if not r or r.rep == "off" then return nil end
    local t = os.date("*t", now)
    local midnight = now - (t.hour * 3600 + t.min * 60 + t.sec)
    local hour = (r.hour or 18) * 3600
    if r.rep == "week" then
        local back = ((t.wday - 1) - (r.wday or 0)) % 7
        local due = midnight - back * 86400 + hour
        if due > now then due = due - 7 * 86400 end
        return due
    end
    local function Target(y, m)
        local days = DaysIn(y, m)
        if (r.mday or 1) == 0 then return days end
        return math.min(r.mday or 1, days)
    end
    local d = Target(t.year, t.month)
    local due = midnight - (t.day - d) * 86400 + hour
    if due > now then
        local py, pm = PrevMonth(t.year, t.month)
        local pd = Target(py, pm)
        due = midnight - (t.day + (DaysIn(py, pm) - pd)) * 86400 + hour
    end
    return due
end

function Events:AnyMailReminder()
    for _, r in pairs(self:MailSV().remind) do
        if r.rep and r.rep ~= "off" then return true end
    end
    return false
end

-- Only while Events is on and a reminder is set (off means off).
function Events:RegisterMailReminder()
    EVENT_MANAGER:UnregisterForUpdate(REMIND_EVENT)
    if not self:AnyMailReminder() then return end
    EVENT_MANAGER:RegisterForUpdate(REMIND_EVENT, REMIND_CHECK_MS, function() self:CheckMailReminder() end)
end

function Events:CheckMailReminder()
    if not self:AnyMailReminder() then
        EVENT_MANAGER:UnregisterForUpdate(REMIND_EVENT)
        return
    end
    if IsUnitInCombat("player") or (self.remindUI and not self.remindUI.win:IsHidden()) then return end
    local now = GetTimeStamp()
    local m = self:MailSV()
    for _, guildId in ipairs(U.GetGuildIds()) do
        local key = tostring(guildId)
        local r = m.remind[key]
        local due = Events.MailDueTime(r, now)
        if due and due > (m.handled[key] or 0) and now >= (m.later[key] or 0) then
            self:ShowMailReminder(guildId, r)
            return
        end
    end
end

function Events:ShowMailReminder(guildId, r)
    local T = GT.Theme
    local ui = self.remindUI
    if not ui then
        local win = FurysGuildToolset_EventsMailRemind
        ui = { win = win }
        SCENE_MANAGER:RegisterTopLevel(win, false)   -- the game only shows windows it knows: without this the reminder never came up
        ui.text = Label("$(parent)Text", win, "", T.FONT_BODY, T.TEXT)
        ui.text:SetWidth(440 - 32)
        ui.text:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 50)
        ui.open = T.Button("$(parent)Open", win, GetString(SI_LIBFURY_W_OPEN), function() self:AnswerMailReminder("open") end,
            GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_WEEKLY_MAIL_VIEW_FOR), "main")
        ui.open:SetDimensions(100, 28)
        ui.open:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
        ui.skip = T.Button("$(parent)Skip", win, GetString(SI_FURYSGUILDTOOLSET_SKIP_THIS_TIME), function() self:AnswerMailReminder("skip") end,
            GetString(SI_FURYSGUILDTOOLSET_NO_MAIL_THIS_TIME_THE_REMINDER))
        ui.skip:SetDimensions(150, 28)
        ui.skip:SetAnchor(RIGHT, ui.open, LEFT, -8, 0)
        ui.later = T.Button("$(parent)Later", win, GetString(SI_FURYSGUILDTOOLSET_LATER_TODAY), function() self:AnswerMailReminder("later") end,
            GetString(SI_FURYSGUILDTOOLSET_ASKS_AGAIN_IN_2_HOURS))
        ui.later:SetDimensions(130, 28)
        ui.later:SetAnchor(RIGHT, ui.skip, LEFT, -8, 0)
        self.remindUI = ui
    end
    ui.guildId = guildId
    if r.rep == "month" then
        ui.text:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_WEEKLY_EVENTS_MAIL_THE_EVENTS_MAIL_IS_DUE), U.GuildName(guildId)))
    else
        ui.text:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_WEEKLY_EVENTS_MAIL_IT_S_DAY), DAY_LONG[(r.wday or 0) + 1], U.GuildName(guildId)))
    end
    U.ShowOnTop(ui.win)
end

function Events:AnswerMailReminder(answer)
    local ui = self.remindUI
    if not ui then return end
    local key = tostring(ui.guildId)
    local m = self:MailSV()
    SCENE_MANAGER:HideTopLevel(ui.win)
    if answer == "later" then
        m.later[key] = GetTimeStamp() + LATER_SECONDS
    else
        m.handled[key] = GetTimeStamp()
        m.later[key] = nil
    end
    if answer == "open" then
        m.guild = ui.guildId
        GT.sv.commSection = "mail"
        GT.Report:Show("crier")
    end
end

-- At login (once the game is ready) the reminder looks once, so one that came due while you
-- were away shows then.
function Events:InitializeMail()
    self:MailSV()
    self:RegisterMailReminder()
    if self:AnyMailReminder() then
        EVENT_MANAGER:RegisterForEvent(REMIND_LOGIN_EVENT, EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent(REMIND_LOGIN_EVENT, EVENT_PLAYER_ACTIVATED)
            zo_callLater(function() self:CheckMailReminder() end, 5000)
        end)
    end
end
