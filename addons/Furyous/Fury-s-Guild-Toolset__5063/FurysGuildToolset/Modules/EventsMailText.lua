-- Weekly mail: reads the pasted week from the sesh calendar and writes the mail from it. See EventsMail.lua.

local GT = FurysGuildToolset
local Events = GT.Events
Events.mailInner = {}   -- what the Events mail files share
local I = Events.mailInner

local DAY_SHORT = { GetString(SI_FURYSGUILDTOOLSET_SUN), GetString(SI_FURYSGUILDTOOLSET_MON), GetString(SI_FURYSGUILDTOOLSET_TUE),
    GetString(SI_FURYSGUILDTOOLSET_WED), GetString(SI_FURYSGUILDTOOLSET_THU), GetString(SI_FURYSGUILDTOOLSET_FRI),
    GetString(SI_FURYSGUILDTOOLSET_SAT) }
local DAY_LONG = { GetString(SI_FURYSGUILDTOOLSET_SUNDAY), GetString(SI_FURYSGUILDTOOLSET_MONDAY), GetString(SI_FURYSGUILDTOOLSET_TUESDAY),
    GetString(SI_FURYSGUILDTOOLSET_WEDNESDAY), GetString(SI_FURYSGUILDTOOLSET_THURSDAY), GetString(SI_FURYSGUILDTOOLSET_FRIDAY),
    GetString(SI_FURYSGUILDTOOLSET_SATURDAY) }
local MONTH_SHORT = { GetString(SI_FURYSGUILDTOOLSET_JAN), GetString(SI_FURYSGUILDTOOLSET_FEB), GetString(SI_FURYSGUILDTOOLSET_MAR),
    GetString(SI_FURYSGUILDTOOLSET_APR), GetString(SI_FURYSGUILDTOOLSET_MAY), GetString(SI_FURYSGUILDTOOLSET_JUN),
    GetString(SI_FURYSGUILDTOOLSET_JUL), GetString(SI_FURYSGUILDTOOLSET_AUG), GetString(SI_FURYSGUILDTOOLSET_SEP),
    GetString(SI_FURYSGUILDTOOLSET_OCT), GetString(SI_FURYSGUILDTOOLSET_NOV), GetString(SI_FURYSGUILDTOOLSET_DEC) }

local DEFAULT_TEMPLATE = {
    subject = GetString(SI_FURYSGUILDTOOLSET_EVENTS_THIS_WEEK_DATES),
    zone = "Central",
    foot = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_IN_OUR_DISCORD_NOT),
    invite = "",
    layout = "day",                               -- day = a [Wednesday, Dec 16] header per day; line = one line per event
    colors = "gold",                              -- only; read by MailLook when headColor etc. are missing
    heading = GetString(SI_FURYSGUILDTOOLSET_GUILD_THIS_WEEK_S_EVENTS),  -- the first line; empty = none
    icon = true,                                  -- only (see colors)
}
local MAIL_DIM = "9A9A9A"
-- A heading color and a note color, each picked from this list, and one of these icons at one of three
-- sizes. Old templates (colors / icon) read as before: see MailLook. Every icon here is one Fury
-- addons already draw.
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
    { id = "daggerfall", label = GetString(SI_FURYSGUILDTOOLSET_DAGGERFALL_BANNER),
        path = "EsoUI/Art/Guild/guildBanner_icon_daggerfall.dds" },
    { id = "ebonheart", label = GetString(SI_FURYSGUILDTOOLSET_EBONHEART_BANNER), path = "EsoUI/Art/Guild/guildBanner_icon_ebonheart.dds" },
    { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NO_ICON) },
}

local function FindById(list, id)
    for _, item in ipairs(list) do if item.id == id then return item end end
end

-- The template's colors and icon: the new fields, or what the old ones meant.
local function MailLook(tpl)
    local old = tpl.colors
    local head = tpl.headColor or (old == "fury" and "violet") or (old == "none" and "none") or "gold"
    local note = tpl.noteColor or (old == "none" and "none") or "sky"
    local icon = tpl.iconId or ((tpl.icon == false) and "none") or "calendar"
    local size = tonumber(tpl.iconSize) or 32
    local h, n, i = FindById(PALETTE, head), FindById(PALETTE, note), FindById(MAIL_ICONS, icon)
    return h and h.hex, n and n.hex, i and i.path and string.format("|t%d:%d:%s|t", size, size, i.path)
end
local NO_EVENTS = GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS)

-- Dates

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

-- Reading the sesh calendar copy

local Trimmed = LibFury.Text.Trimmed

-- "8pm", "8 PM", "8:30pm", "8:30 p.m.", "20:00" -> "8 PM", "8:30 PM", "8 PM"; anything else -> nil.
local function TimeOf(text)
    local s = Trimmed(text):lower()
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
    for _,
            pattern in ipairs({ "^(%d%d?:%d%d%s*[AaPp]%.?[Mm]%.?)%s+(.+)$", "^(%d%d?%s*[AaPp]%.?[Mm]%.?)%s+(.+)$",
                "^(%d%d?:%d%d)%s+(.+)$" }) do
        local t, rest = line:match(pattern)
        if t and TimeOf(t) then return TimeOf(t), Trimmed(rest) end
    end
    return nil
end

-- text: the copy from the sesh calendar page. today = { y =, m =, d = } (your own date). A line that
-- is only a number is a day of the month. The lines under it are that day's events: a name, then
-- (usually) its time.
local function DayLine(raw)
    local n = Trimmed(raw:gsub("\194\160", " ")):match("^(%d%d?)$")
    n = n and tonumber(n)
    if n and n >= 1 and n <= 31 then return n end
    return nil
end

-- The first number's month. When last, this or next month makes the days read cover today, that month
-- (a whole month pasted on the 17th or later starts with 1, and was read as next month). Otherwise, as
-- before, the date with the first number nearest to today.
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
    local function DayStarts(n)
        if not y then
            y, m = FirstMonth(text, today)
        elseif n < prevDay then
            y, m = NextMonth(y, m)
        end
        prevDay = n
        day = n <= DaysIn(y, m) and { y = y, m = m, d = n } or nil
        first = first or day
        last = day or last
    end
    local function EventLine(line)
        local time = TimeOf(line)
        -- A time on its own belongs to the event above it that has none yet.
        local ev = list[#list]
        if time and ev and ev.day == day and not ev.time then ev.time = time end
        if time then return end
        local leadTime, rest = SplitLeadingTime(line)
        list[#list + 1] = { day = day, y = day.y, m = day.m, d = day.d, title = rest or line, time = leadTime }
    end
    for raw in (tostring(text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local line = Trimmed(raw:gsub("\194\160", " "))
        local n = line ~= "" and DayLine(raw)
        if n then
            DayStarts(n)
        elseif line ~= "" and day then
            EventLine(line)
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

-- Which events go in, in day order.
local function PickEvents(events, today, weekOnly, mail)
    local from = DayNumber(today.y, today.m, today.d)
    local kept = {}
    mail.lo, mail.hi = nil, nil
    local order = {}   -- paste order: events on one day stay in the order sesh lists them
    for i, ev in ipairs(events) do
        local n = DayNumber(ev.y, ev.m, ev.d)
        order[ev] = i
        if not weekOnly or (n >= from and n <= from + 7) then
            kept[#kept + 1] = ev
            if not mail.lo or n < mail.lo.n then mail.lo = { n = n, y = ev.y, m = ev.m, d = ev.d } end
            if not mail.hi or n > mail.hi.n then mail.hi = { n = n, y = ev.y, m = ev.m, d = ev.d } end
        end
    end
    table.sort(kept, function(a, b)
        local na, nb = DayNumber(a.y, a.m, a.d), DayNumber(b.y, b.m, b.d)
        if na ~= nb then return na < nb end
        return order[a] < order[b]
    end)

    mail.from, mail.kept = from, kept
end

local function AddHeading(tpl, guildName, trader, headHex, noteHex, iconCode, Color, parts)
    -- The heading, with the calendar icon.
    local heading = Trimmed((tpl.heading or ""):gsub("{guild}", function() return guildName or "" end))
    heading = Trimmed(heading:gsub("%[%s*:%s*", "[ "))   -- "{guild}: " with no guild name
    if heading ~= "" then
        parts[#parts + 1] = (iconCode and (iconCode .. " ") or "") .. Color(headHex, heading)
    end
    if tpl.trader == "show" and trader and trader ~= "" then
        parts[#parts + 1] = Color(noteHex, GetString(SI_FURYSGUILDTOOLSET_TRADER)) .. " " .. trader
    end
end

local function AddNotes(notes, noteHex, Color, parts)
    -- This week's notes, each its own paragraph; "Label: text" gets a colored label.
    for line in (tostring(notes or "") .. "\n"):gmatch("([^\n]*)\n") do
        line = Trimmed(line)
        if line ~= "" then
            local label, rest = line:match("^([^:]+):%s*(.*)$")
            if label and #label <= 20 then
                parts[#parts + 1] = Color(noteHex, label .. ":") .. (rest ~= "" and (" " .. rest) or "")
            else
                parts[#parts + 1] = line
            end
        end
    end
end

local function GroupByDay(tpl, today, weekOnly, pastedFirst, pastedLast, mail)
    local from, kept = mail.from, mail.kept

    -- The events, a day at a time: every day from the first to the last with "No events" on
    -- the empty ones, or only the days that have events.
    local byNumber = {}
    mail.days = {}
    for _, ev in ipairs(kept) do
        local n = DayNumber(ev.y, ev.m, ev.d)
        if not byNumber[n] then
            byNumber[n] = { n = n, y = ev.y, m = ev.m, d = ev.d, events = {} }
            mail.days[#mail.days + 1] = byNumber[n]
        end
        table.insert(byNumber[n].events, ev)
    end
    if tpl.emptyDays == "show" and mail.lo then
        -- Show every day the paste covers (the sesh calendar's day numbers, Dec 14-19), not only the
        -- days between the first and the last event; with Show: Next 7 days, only the ones in that
        -- week.
        local a, b = mail.lo, mail.hi
        if pastedFirst and pastedLast then
            local pf = DayNumber(pastedFirst.y, pastedFirst.m, pastedFirst.d)
            local pl = DayNumber(pastedLast.y, pastedLast.m, pastedLast.d)
            local start = pastedFirst
            if weekOnly and pf < from then pf, start = from, today end
            if weekOnly and pl > from + 7 then pl = from + 7 end
            if pf < a.n then a = { n = pf, y = start.y, m = start.m, d = start.d } end
            if pl > b.n then b = { n = pl } end
        end
        mail.lo, mail.hi = a, { n = b.n }
        mail.days = {}
        local y, m, d = a.y, a.m, a.d
        for n = a.n, b.n do
            mail.days[#mail.days + 1] = byNumber[n] or { n = n, y = y, m = m, d = d, events = {} }
            mail.hi = { n = n, y = y, m = m, d = d }
            d = d + 1
            if d > DaysIn(y, m) then d = 1; y, m = NextMonth(y, m) end
        end
    end
end

-- The events, in the look the template picks.
local function AddDays(dayHex, Color, zone, parts, layout, DayName, TimeTitle, mail)
    if layout == "line" then
        local lines = {}
        for _, day in ipairs(mail.days) do
            for _, ev in ipairs(day.events) do
                local when = DayName(day) .. (ev.time and (", " .. ev.time .. (zone ~= "" and (" " .. zone) or "")) or "")
                lines[#lines + 1] = Color(dayHex, when) .. " - " .. Events.ShownName(ev.title)
            end
            if #day.events == 0 then
                lines[#lines + 1] = Color(dayHex, DayName(day)) .. " - " .. NO_EVENTS
            end
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    elseif layout == "timefirst" then
        local lines = {}
        for _, day in ipairs(mail.days) do
            for _, ev in ipairs(day.events) do
                lines[#lines + 1] = Color(dayHex, ev.time or "--") .. "  -  " .. DayName(day) .. "  -  "
                    .. Events.ShownName(ev.title)
            end
            if #day.events == 0 then
                lines[#lines + 1] = Color(dayHex, "--") .. "  -  " .. DayName(day) .. "  -  " .. NO_EVENTS
            end
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    elseif layout == "compact" then
        local lines = {}
        for _, day in ipairs(mail.days) do
            local list = {}
            for _, ev in ipairs(day.events) do list[#list + 1] = TimeTitle(ev, " ") end
            lines[#lines + 1] = Color(dayHex, DayName(day) .. ":") .. " " .. (#list > 0 and table.concat(list, " / ") or NO_EVENTS)
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    elseif layout == "agenda" then
        local lines = {}
        for _, day in ipairs(mail.days) do
            lines[#lines + 1] = Color(dayHex, DayName(day, true))
            for _, ev in ipairs(day.events) do lines[#lines + 1] = "   \194\187 " .. TimeTitle(ev, "  ") end
            if #day.events == 0 then lines[#lines + 1] = "   \194\187 " .. NO_EVENTS end
        end
        if #lines > 0 then parts[#parts + 1] = table.concat(lines, "\n") end
    else   -- day, banner: a block per day
        for _, day in ipairs(mail.days) do
            local w = WeekdayOf(day.y, day.m, day.d) + 1
            local head = string.format("%s, %s %d", DAY_LONG[w], MONTH_SHORT[day.m], day.d)
            head = layout == "banner" and ("== " .. head:upper() .. " ==") or ("[" .. head .. "]")
            local block = { Color(dayHex, head) }
            for _, ev in ipairs(day.events) do block[#block + 1] = TimeTitle(ev, " - ") end
            if #day.events == 0 then block[#block + 1] = NO_EVENTS end
            parts[#parts + 1] = table.concat(block, "\n")
        end
    end
end

local function AddFoot(tpl, headHex, noteHex, zone, byDay, parts, mail)
    local kept = mail.kept

    -- The last lines, dimmed. By day the time zone is said once here instead of on each time.
    local invite = Trimmed(tpl.invite)
    local foot = {}
    if byDay and zone ~= "" and #kept > 0 then
        foot[1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TIMES_ARE_ZONE), zone)
    end
    for line in (tostring(tpl.foot or "") .. "\n"):gmatch("([^\n]*)\n") do
        if not (line:find("{invite}", 1, true) and invite == "") then
            foot[#foot + 1] = (line:gsub("{invite}", function() return invite end))
        end
    end
    local footText = Trimmed(table.concat(foot, "\n"))
    if footText ~= "" then
        parts[#parts + 1] = (headHex or noteHex) and ("|c" .. MAIL_DIM .. footText .. "|r") or footText
    end
end

-- Builds the mail. events/first/last from ParseCalendar; tpl = the guild's template;
-- weekOnly keeps today and the 7 days after it (the same weekday next week included).
-- notes = this week's lines for the top ("Special: ..."), guildName fills {guild}.
function Events.MailText(events, tpl, today, weekOnly, notes, guildName, pastedFirst, pastedLast, trader)
    local mail = {}
    tpl = tpl or DEFAULT_TEMPLATE
    PickEvents(events, today, weekOnly, mail)
    local headHex, noteHex, iconCode = MailLook(tpl)
    local dayHex = not tpl.plainDays and headHex or nil
    local function Color(hex, text)
        if not hex or text == "" then return text end
        return "|c" .. hex .. text .. "|r"
    end
    local zone = Trimmed(tpl.zone)
    local byDay = tpl.layout ~= "line"   -- every look but One line per event says the time zone once, at the end
    local parts = {}
    AddHeading(tpl, guildName, trader, headHex, noteHex, iconCode, Color, parts)
    AddNotes(notes, noteHex, Color, parts)
    GroupByDay(tpl, today, weekOnly, pastedFirst, pastedLast, mail)
    local layout = tpl.layout or "day"
    local function DayName(day, long)
        local w = WeekdayOf(day.y, day.m, day.d) + 1
        return string.format("%s %s %d", long and DAY_LONG[w] or DAY_SHORT[w], MONTH_SHORT[day.m], day.d)
    end
    local function TimeTitle(ev, gap) return (ev.time and (ev.time .. gap) or "") .. Events.ShownName(ev.title) end
    AddDays(dayHex, Color, zone, parts, layout, DayName, TimeTitle, mail)
    AddFoot(tpl, headHex, noteHex, zone, byDay, parts, mail)

    local dates = DateRange(mail.lo, mail.hi)
    local subject = Trimmed((tpl.subject or ""):gsub("{dates}", dates))
    subject = Trimmed(subject:gsub("%(%s*%)", ""))
    -- A colored subject only when the codes still fit the game's subject limit.
    if headHex and subject ~= "" and ZoUTF8StringLength(subject) + 10 <= MAIL_MAX_SUBJECT_CHARACTERS then
        subject = "|c" .. headHex .. subject .. "|r"
    end
    return subject, table.concat(parts, "\n\n"), #mail.kept
end

I.DAY_LONG, I.DEFAULT_TEMPLATE, I.PALETTE, I.MAIL_ICONS, I.DaysIn = DAY_LONG, DEFAULT_TEMPLATE, PALETTE, MAIL_ICONS, DaysIn
I.PrevMonth = PrevMonth
