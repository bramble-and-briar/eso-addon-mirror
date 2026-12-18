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

local DAY_SHORT = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local DAY_LONG = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTH_SHORT = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local DEFAULT_TEMPLATE = {
    subject = "Events this week ({dates})",
    zone = "Central",
    foot = "Sign up in our Discord.\nNot in it yet? Join: {invite}",
    invite = "",
    -- 2026.12.13.04 (Albert: "you're not going to let this other guild's addon out fancy you?"):
    layout = "day",                               -- day = a [Wednesday, Dec 16] header per day; line = one line per event
    colors = "gold",                              -- 2026.12.13.04 only; read by MailLook when headColor etc. are missing
    heading = "[ {guild}: This week's events ]",  -- the first line; empty = none
    icon = true,                                  -- 2026.12.13.04 only (see colors)
}
local MAIL_DIM = "9A9A9A"
-- 2026.12.13.06 (Albert: "options for Colors and Icons"): a heading color and a note color, each
-- picked from this list, and one of these icons at one of three sizes. Old templates (colors /
-- icon) read as before: see MailLook. Every icon here is one Fury addons already draw.
local PALETTE = {
    { id = "violet", label = "Fury violet", hex = "A08CFF" },
    { id = "gold", label = "Gold", hex = "E8C66B" },
    { id = "sky", label = "Sky blue", hex = "5CC2FF" },
    { id = "green", label = "Green", hex = "7BD88F" },
    { id = "teal", label = "Teal", hex = "4FD1C5" },
    { id = "red", label = "Red", hex = "FF6B6B" },
    { id = "orange", label = "Orange", hex = "FFA94D" },
    { id = "pink", label = "Pink", hex = "FF8AD8" },
    { id = "white", label = "White", hex = "FFFFFF" },
    { id = "silver", label = "Silver", hex = "B8B8C8" },
    { id = "none", label = "None (no color)" },
}
local MAIL_ICONS = {
    { id = "calendar", label = "Calendar", path = "EsoUI/Art/Icons/MapKey/mapkey_events.dds" },
    { id = "guilds", label = "Guilds", path = "EsoUI/Art/MainMenu/menuBar_guilds_up.dds" },
    { id = "heraldry", label = "Heraldry", path = "EsoUI/Art/Guild/tabIcon_heraldry_up.dds" },
    { id = "achievement", label = "Achievement", path = "EsoUI/Art/Journal/journal_tabIcon_achievements_up.dds" },
    { id = "champion", label = "Champion star", path = "EsoUI/Art/Champion/champion_icon.dds" },
    { id = "mail", label = "Mail", path = "EsoUI/Art/MainMenu/menuBar_mail_up.dds" },
    { id = "housing", label = "Housing", path = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds" },
    { id = "tank", label = "Tank shield", path = "EsoUI/Art/LFG/LFG_tank_up.dds" },
    { id = "aldmeri", label = "Aldmeri banner", path = "EsoUI/Art/Guild/guildBanner_icon_aldmeri.dds" },
    { id = "daggerfall", label = "Daggerfall banner", path = "EsoUI/Art/Guild/guildBanner_icon_daggerfall.dds" },
    { id = "ebonheart", label = "Ebonheart banner", path = "EsoUI/Art/Guild/guildBanner_icon_ebonheart.dds" },
    { id = "none", label = "No icon" },
}
local ICON_SIZES = {
    { id = 24, label = "Small" },
    { id = 32, label = "Medium" },
    { id = 40, label = "Large" },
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
    { id = "day", label = "By day [brackets]" },
    { id = "banner", label = "Banner days" },
    { id = "agenda", label = "Agenda" },
    { id = "timefirst", label = "Time first" },
    { id = "compact", label = "Compact (a line per day)" },
    { id = "line", label = "One line per event" },
}
local EMPTY_CHOICES = {
    { id = "skip", label = "Empty days: Skip" },
    { id = "show", label = "Empty days: No events" },
}
local NO_EVENTS = "No events"
-- 2026.12.17.09 (Albert: "trader name and location"): a Trader: line under the heading, off by
-- default. The game's text already says where it is ("Zulgozu in Daggerfall"), as on its Home page.
local TRADER_CHOICES = {
    { id = "off", label = "Trader: Leave out" },
    { id = "show", label = "Trader: Under the heading" },
}
local ZONE_CHOICES = {
    { id = "Central", label = "Central" }, { id = "Eastern", label = "Eastern" },
    { id = "Mountain", label = "Mountain" }, { id = "Pacific", label = "Pacific" },
    { id = "UTC", label = "UTC" }, { id = "", label = "None (no time zone in the mail)" },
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
-- a name, then (usually) its time. The month isn't in the copy: the first day number is taken as
-- the date with that number nearest to today, and each smaller number after a bigger one starts
-- the next month. Returns { { y, m, d, title, time }, ... } and the first and last day read.
function Events.ParseCalendar(text, today)
    local list, first, last = {}, nil, nil
    local y, m, prevDay, day = nil, nil, nil, nil
    for raw in (tostring(text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local line = Trim(raw:gsub("\194\160", " "))
        if line ~= "" then
            local n = line:match("^(%d%d?)$")
            n = n and tonumber(n)
            if n and n >= 1 and n <= 31 then
                if not y then
                    y, m = today.y, today.m
                    if n - today.d > 15 then
                        y, m = PrevMonth(y, m)
                    elseif today.d - n > 15 then
                        y, m = NextMonth(y, m)
                    end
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
        parts[#parts + 1] = Color(noteHex, "Trader:") .. " " .. trader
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
    if byDay and zone ~= "" and #kept > 0 then foot[1] = "Times are " .. zone .. "." end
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
    local list = { { id = "all", label = "All ranks" } }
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
    if type(value) ~= "table" then return {}, "all ranks" end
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
    if text == "" then text = "the game said no (" .. tostring(result) .. ")" end
    return text
end

function Events:MailProblem(guildId, subject, body)
    if not guildId then return "You're not in a guild." end
    if not CanMail(guildId) then
        return string.format("You don't have the guild mail permission in %s (the guild's ranks settings: send and delete guild mail).", U.GuildName(guildId))
    end
    if Trim(subject) == "" and Trim(body) == "" then return "The mail is empty. Paste the calendar first." end
    if ZoUTF8StringLength(subject) > MAIL_MAX_SUBJECT_CHARACTERS then
        return string.format("The subject is too long (%d of %d characters).", ZoUTF8StringLength(subject), MAIL_MAX_SUBJECT_CHARACTERS)
    end
    if ZoUTF8StringLength(body) > MAIL_MAX_BODY_CHARACTERS then
        return string.format("The mail is too long (%d of %d characters). Shorten it, or pick Show: Next 7 days.", ZoUTF8StringLength(body), MAIL_MAX_BODY_CHARACTERS)
    end
    if self.mailBusy then return "Still waiting for the game's answer to the last send." end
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
    local text = string.format("To: %s, %s\nSubject: %s|r\n\n%s|r", U.GuildName(guildId), rankNames, subject, body)
    if old and sent then
        text = text .. string.format("\n\nThe last weekly mail (sent %s) is deleted first.", os.date("%b %d", sent.at):gsub(" 0", " "))
    elseif GetNumActiveGuildMailsForGuild(guildId) >= MAX_GUILD_MAIL_PER_GUILD then
        U.Print("%s already has %d guild mails, the most it can have. Delete one in the game's Guild > Guild Mail first.", U.GuildName(guildId), MAX_GUILD_MAIL_PER_GUILD)
        return
    end
    GT.Theme.Confirm("Send guild mail?", text, "Send", function() self:SendMail(guildId, subject, body) end)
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
        if self.mailBusy == job then self:MailDone("No answer from the game about the guild mail. Check Guild > Guild Mail, then try again.") end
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
                U.Print("Couldn't delete last week's mail: %s Sending the new one anyway.", ResultText(result))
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
                EVENT_MANAGER:RegisterForEvent(UPDATE_EVENT, EVENT_GUILD_MAIL_UPDATE, function() self:RememberSentMail(job.guildId) end)
            end
            self:MailDone(string.format("Guild mail sent to %s (%s)%s.", U.GuildName(job.guildId), rankNames,
                job.deleted and ", last week's mail deleted" or ""))
        else
            self:MailDone("The guild mail wasn't sent: " .. ResultText(result))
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
        guilds[#guilds + 1] = { id = id, label = name, text = CanMail(id) and name or ("|c8A86B0" .. name .. " (no guild mail permission)|r") }
    end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    local footer = {}
    if #guilds > 0 then
        footer[#footer + 1] = GT.Report.ChoiceButton("Guild: ", guilds, guildId,
            "The guild that gets the mail. Guilds where your rank can't send guild mail are dimmed. Each guild has its own template, ranks and reminder.",
            function(id) m.guild = id; self:MailRefreshPanel() end)
        footer[#footer + 1] = GT.Report.ChoiceButton("Ranks: ", self:RankChoices(guildId), self:MailRanks(guildId),
            "Who gets the mail: All ranks, or only the ranks you tick. Remembered for each guild.",
            function(value) m.ranks[tostring(guildId)] = value end, true)
    end
    footer[#footer + 1] = { label = "Clear", width = 90, tip = "Empties the paste and the mail. The template and the reminder stay.",
        fn = function() self:MailClear() end }
    footer[#footer + 1] = { label = "Send guild mail", width = 170, main = true,
        tip = "Asks first, then sends the mail to the guild and ranks picked, with the game's guild mail. The last weekly mail the Toolset sent in that guild is deleted first. Mails you wrote yourself are never touched. A guild can have 5 guild mails at a time; each lasts 14 days.",
        fn = function() self:AskSendMail() end }
    return footer
end

function Events:MailSummary()
    local guildId = self:MailGuild()
    if not guildId then return "You're not in a guild." end
    local m = self:MailSV()
    local parts = {}
    if CanMail(guildId) then
        parts[#parts + 1] = "|c5EE6A0OK:|r you can send guild mail in " .. U.GuildName(guildId) .. "."
    else
        parts[#parts + 1] = "|cFFA45CNo permission:|r your rank can't send guild mail in " .. U.GuildName(guildId) .. "."
    end
    local sent = m.sent[tostring(guildId)]
    if sent and self:OldMail(guildId) then
        parts[#parts + 1] = string.format("Last week's mail (sent %s) is deleted when you send.", (os.date("%b %d", sent.at):gsub(" 0", " ")))
    end
    parts[#parts + 1] = string.format("Guild mails: %d of %d.", GetNumActiveGuildMailsForGuild(guildId), MAX_GUILD_MAIL_PER_GUILD)
    if self.mailBusy then parts[#parts + 1] = "|cFFC857Sending...|r" end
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
        U.Print("No events found in the paste. On the sesh calendar page, copy from the first day number down to the last event, then Ctrl+V here.")
        return
    end
    local guildId = self:MailGuild()
    local subject, body, count = Events.MailText(events, self:MailTemplate(guildId), today, m.week, m.notes, guildId and U.GuildName(guildId),
        pastedFirst, pastedLast, self:MailTraderText(guildId))
    m.subject, m.body = subject, body
    self:MailFillBoxes()
    if count == 0 and not quiet then
        U.Print("None of the %d events read are in the next 7 days. Pick Show: Everything pasted to use them all.", #events)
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
    ui.pasteHead = Label("$(parent)PasteHead", root, "1. Paste the sesh calendar", T.FONT_HEADER, T.BLUE)
    ui.pasteHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local pasteHint = Label("$(parent)PasteHint", root, "Ctrl+V", T.FONT_SMALL, T.MUTED)
    pasteHint:SetAnchor(BOTTOMRIGHT, ui.pasteHead, BOTTOMLEFT, LEFT_W, 0)
    ui.pasteBack, ui.paste = EditBox("$(parent)Paste", root, true, MAX_PASTE,
        "On the sesh calendar page, select from the first day number down to the last event, copy (Ctrl+C) and paste it here (Ctrl+V). Each day number, event name and time is read, and the mail on the right is written right away.")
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
    ui.notesHead = Label("$(parent)NotesHead", root, "Notes at the top", T.FONT_BODY, T.SUB)
    ui.notesHead:SetAnchor(TOPLEFT, ui.show, BOTTOMLEFT, 0, 12)
    local notesHint = Label("$(parent)NotesHint", root, "this week only, one per line", T.FONT_SMALL, T.MUTED)
    notesHint:SetAnchor(BOTTOMRIGHT, ui.notesHead, BOTTOMLEFT, LEFT_W, 0)
    ui.notesBack, ui.notes = EditBox("$(parent)Notes", root, true, 400,
        "Lines for the top of this week's mail, like \"Special: Holiday screenshot hunt (see Discord)\". The word before the colon is colored. Not saved in the template, so old notes don't hang around: Clear empties them. The mail is written again as you type.")
    ui.notesBack:SetHeight(64)
    ui.notesBack:SetAnchor(TOPLEFT, ui.notesHead, BOTTOMLEFT, 0, 4)
    ui.notesBack:SetAnchor(TOPRIGHT, ui.notesHead, BOTTOMLEFT, LEFT_W, 4)
    ui.notes:SetHandler("OnTextChanged", function(control) Changed("notes", control:GetText()) end)

    -- Left: 3. the reminder.
    ui.remindHead = Label("$(parent)RemindHead", root, "3. Reminder", T.FONT_HEADER, T.BLUE)
    ui.remindHead:SetAnchor(TOPLEFT, ui.notesBack, BOTTOMLEFT, 0, 14)
    local remindHint = Label("$(parent)RemindHint", root, "a pop-up only, never sends", T.FONT_SMALL, T.MUTED)
    remindHint:SetAnchor(BOTTOMRIGHT, ui.remindHead, BOTTOMLEFT, LEFT_W, 0)
    ui.rep = T.DropDown("$(parent)Repeat", root)
    ui.rep:SetAnchor(TOPLEFT, ui.remindHead, BOTTOMLEFT, 0, 8)
    ui.day = T.DropDown("$(parent)Day", root)
    ui.day:SetAnchor(TOPLEFT, ui.rep, BOTTOMLEFT, 0, 6)
    ui.hour = T.DropDown("$(parent)Hour", root)
    ui.hour:SetAnchor(LEFT, ui.day, RIGHT, 8, 0)

    -- Right: 2. the mail.
    ui.mailHead = Label("$(parent)MailHead", root, "2. The guild mail", T.FONT_HEADER, T.BLUE)
    ui.mailHead:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 0)
    ui.count = Label("$(parent)Count", root, "", T.FONT_SMALL, T.SUB)
    ui.count:SetAnchor(BOTTOMRIGHT, root, TOPRIGHT, 0, ui.mailHead:GetTextHeight())
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", root, false, MAIL_MAX_SUBJECT_CHARACTERS,
        "The mail's subject, filled from the template when you paste; you can change it.")
    ui.subjectBack:SetHeight(30)
    ui.subjectBack:SetAnchor(TOPLEFT, ui.mailHead, BOTTOMLEFT, 0, 6)
    ui.subjectBack:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, ui.mailHead:GetTextHeight() + 6)
    ui.subject:SetHandler("OnTextChanged", function(control) self:MailSV().subject = control:GetText() end)
    ui.bodyBack, ui.body = EditBox("$(parent)Body", root, true, BODY_BOX_CHARS,
        "The mail as it will go out, written when you paste; you can change it (a new paste or note writes it again). A guild mail holds " .. MAIL_MAX_BODY_CHARACTERS .. " characters.")
    ui.bodyBack:SetAnchor(TOPLEFT, ui.subjectBack, BOTTOMLEFT, 0, 8)
    ui.bodyBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -40)
    ui.body:SetHandler("OnTextChanged", function(control)
        self:MailSV().body = control:GetText()
        self:MailCount()
    end)
    ui.tplNote = Label("$(parent)TplNote", root, "", T.FONT_SMALL, T.MUTED)
    ui.tplNote:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, LEFT_W + 24, -6)
    ui.tplButton = T.Button("$(parent)Template", root, "Edit template", function() self:OpenMailTemplate() end,
        "The mail template for this guild: the subject, the time zone written after each time, the last lines and your Discord invite.")
    ui.tplButton:SetDimensions(150, 28)
    ui.tplButton:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -2)
    ui.preview = T.Button("$(parent)Preview", root, "Preview", function() self:MailPreview() end,
        "Shows the mail with its colors and icon, the way the game will show it.")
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
        ui.count:SetText(string.format("|cFF6B86X too long: %d / %d|r", n, MAIL_MAX_BODY_CHARACTERS))
    else
        ui.count:SetText(string.format("|c5EE6A0OK|r %d / %d", n, MAIL_MAX_BODY_CHARACTERS))
    end
end

-- The mail as the game will show it: a pop-up label shows the colors and the icon.
function Events:MailPreview()
    local m = self:MailSV()
    if Trim(m.body) == "" then U.Print("Nothing to preview yet: paste the calendar first.") return end
    GT.Theme.Confirm(Trim(m.subject) ~= "" and ((m.subject or "") .. "|r") or "Preview", (m.body or "") .. "|r", "Send...", function() self:AskSendMail() end)   -- 2026.12.13.08: Cancel closes; one Close button was a twin of Cancel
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
    T.SetDrop(ui.show, { prefix = "Show: ", value = m.week and "week" or "all",
        choices = { { id = "week", label = "Next 7 days" }, { id = "all", label = "Everything pasted" } },
        tip = "Next 7 days: only events from today to the same day next week go in the mail, so pasting a whole month still makes one week. Everything pasted: all of them.",
        onPick = function(id) m.week = (id == "week"); self:MailRead(true); self:MailRefreshPanel() end })

    local r = self:MailReminder(guildId)
    local function Changed()
        m.handled[tostring(guildId)] = GetTimeStamp()   -- a new reminder starts with the next due time
        m.later[tostring(guildId)] = nil
        self:RegisterMailReminder()
        self:MailRefreshPanel()
    end
    T.SetDrop(ui.rep, { prefix = "Repeat: ", value = r.rep, min = 200,
        choices = { { id = "off", label = "Off" }, { id = "week", label = "Every week" }, { id = "month", label = "Every month" } },
        tip = "A pop-up that reminds you to send the mail: every week on a day, or every month on a date. It never sends anything by itself. Set for each guild.",
        onPick = function(id) r.rep = id; Changed() end })
    local dayChoices, dayValue = {}
    if r.rep == "month" then
        for d = 1, 28 do dayChoices[#dayChoices + 1] = { id = d, label = Ordinal(d) } end
        dayChoices[#dayChoices + 1] = { id = 0, label = "Last day" }
        dayValue = r.mday
    else
        for d = 0, 6 do dayChoices[#dayChoices + 1] = { id = d, label = DAY_LONG[d + 1] } end
        dayValue = r.wday
    end
    T.SetDrop(ui.day, { prefix = "On: ", value = dayValue, choices = dayChoices, allId = false, min = 200,
        tip = r.rep == "month" and "The date each month. The 28th is the last number offered so no month is skipped; Last day is the month's last day." or "The day each week.",
        onPick = function(id)
            if r.rep == "month" then r.mday = id else r.wday = id end
            Changed()
        end })
    T.SetDrop(ui.hour, { prefix = "At: ", value = r.hour, choices = HourChoices(), allId = false, min = 120,
        tip = "The time, your own clock. If you aren't logged in then, it shows at your next login.",
        onPick = function(id) r.hour = id; Changed() end })
    ui.day:SetHidden(r.rep == "off")
    ui.hour:SetHidden(r.rep == "off")
    ui.tplNote:SetText("Built from the mail template for " .. (guildId and U.GuildName(guildId) or "your guild"))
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
    local subjectLabel = Row("Subject", "Subject")
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", win, false, MAIL_MAX_SUBJECT_CHARACTERS,
        "{dates} becomes the week's dates, like Dec 14-19.")
    ui.subjectBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.subjectBack:SetAnchor(LEFT, subjectLabel, RIGHT, 0, 0)
    local zoneLabel = Row("Zone", "Time zone", subjectLabel, 20)
    ui.zone = T.DropDown("$(parent)ZoneDrop", win)
    ui.zone:SetAnchor(LEFT, zoneLabel, RIGHT, 0, 0)
    ui.trader = T.DropDown("$(parent)TraderDrop", win)
    ui.trader:SetAnchor(LEFT, ui.zone, RIGHT, 8, 0)
    local footLabel = Row("Foot", "Last lines", zoneLabel, 20)
    ui.footBack, ui.foot = EditBox("$(parent)Foot", win, true, 400,
        "The lines at the end of the mail. {invite} becomes your Discord invite; a line with {invite} is left out while the invite is empty.")
    ui.footBack:SetDimensions(W - 2 * X - LABEL_W, 70)
    ui.footBack:SetAnchor(TOPLEFT, footLabel, TOPRIGHT, 0, -4)
    local inviteLabel = Row("Invite", "Discord invite", footLabel, 62)
    ui.inviteBack, ui.invite = EditBox("$(parent)Invite", win, false, 100,
        "Your Discord invite, like discord.gg/abc123 (shorter is easier to type: mail text can't be clicked). Set the invite to never expire in Discord. Leave it empty and its line is left out.")
    ui.inviteBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.inviteBack:SetAnchor(LEFT, inviteLabel, RIGHT, 0, 0)
    -- 2026.12.13.04: the look of the mail.
    local headingLabel = Row("Heading", "Heading line", inviteLabel, 20)
    ui.headingBack, ui.heading = EditBox("$(parent)Heading", win, false, 80,
        "The first line of the mail, in the heading color. {guild} becomes the guild's name. Leave it empty for no heading.")
    ui.headingBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.headingBack:SetAnchor(LEFT, headingLabel, RIGHT, 0, 0)
    local lookLabel = Row("Look", "Look", headingLabel, 20)
    ui.layout = T.DropDown("$(parent)LayoutDrop", win)
    ui.layout:SetAnchor(LEFT, lookLabel, RIGHT, 0, 0)
    ui.empty = T.DropDown("$(parent)EmptyDrop", win)
    ui.empty:SetAnchor(LEFT, ui.layout, RIGHT, 8, 0)
    -- 2026.12.13.06: heading color + note color, icon + icon size.
    local colorsLabel = Row("Colors", "Colors", lookLabel, 20)
    ui.headColor = T.DropDown("$(parent)HeadColorDrop", win)
    ui.headColor:SetAnchor(LEFT, colorsLabel, RIGHT, 0, 0)
    ui.noteColor = T.DropDown("$(parent)NoteColorDrop", win)
    ui.noteColor:SetAnchor(LEFT, ui.headColor, RIGHT, 8, 0)
    local iconLabel = Row("Icon", "Icon", colorsLabel, 20)
    ui.icon = T.DropDown("$(parent)IconDrop", win)
    ui.icon:SetAnchor(LEFT, iconLabel, RIGHT, 0, 0)
    ui.iconSize = T.DropDown("$(parent)IconSizeDrop", win)
    ui.iconSize:SetAnchor(LEFT, ui.icon, RIGHT, 8, 0)
    local hint = Label("$(parent)Hint", win, "{dates} = the week's dates.  {guild} = the guild's name.  {invite} = the Discord invite.  A line whose field is empty is left out.  Colors and the icon count toward the 700 characters.  Saved for this guild.", T.FONT_SMALL, T.MUTED)
    hint:SetWidth(W - 2 * X)
    hint:SetAnchor(TOPLEFT, iconLabel, BOTTOMLEFT, 0, 18)
    ui.save = T.Button("$(parent)Save", win, "Save", function() self:SaveMailTemplate() end,
        "Saves the template for this guild and writes the mail again from the paste.", "main")
    ui.save:SetDimensions(130, 28)
    ui.save:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -X, -14)
    local cancel = T.Button("$(parent)Cancel", win, "Cancel", function() SCENE_MANAGER:HideTopLevel(win) end, "Close without saving.")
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
    FurysGuildToolset_EventsMailTemplateTitle:SetText("Mail template: " .. (guildId and U.GuildName(guildId) or "your guild"))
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
            tip = "How the events are laid out. By day: a [Wednesday, Dec 16] header with the day's events under it. Banner days: == WEDNESDAY, DEC 16 == headers. Agenda: the day's name, its events indented under it. Time first: 8 PM  -  Wed Dec 16  -  Event. Compact: one line per day, its events joined with /. One line per event: Wed Dec 16, 8 PM Central - Event. All but the last say the time zone once, at the end.",
            onPick = function(id) ui.layoutValue = id; SetLook() end })
        T.SetDrop(ui.empty, { value = ui.emptyValue, choices = EMPTY_CHOICES, allId = false, min = 205,
            tip = "Days with no events (every day the paste covers): leave them out, or show them with \"No events\" so the mail covers the whole week. Each shown empty day costs about 25 of the 700 characters.",
            onPick = function(id) ui.emptyValue = id; SetLook() end })
        T.SetDrop(ui.trader, { value = ui.traderValue, choices = TRADER_CHOICES, allId = false, min = 230,
            tip = "A Trader: line under the heading with this week's guild trader and where it is, as the guild's Home page shows it (Zulgozu in Daggerfall). No trader this week: no line.",
            onPick = function(id) ui.traderValue = id; SetLook() end })
        T.SetDrop(ui.headColor, { value = ui.headValue, choices = ColorChoices("Heading: "), allId = false, min = 205,
            tip = "The color of the heading line, the day headers and the subject. The last lines are always dimmed gray. Every color costs the same characters.",
            onPick = function(id) ui.headValue = id; SetLook() end })
        T.SetDrop(ui.noteColor, { value = ui.noteValue, choices = ColorChoices("Notes: "), allId = false, min = 205,
            tip = "The color of a note's label at the top of the mail, the word before the colon (Special:).",
            onPick = function(id) ui.noteValue = id; SetLook() end })
        T.SetDrop(ui.icon, { value = ui.iconValue, choices = iconChoices, allId = false, min = 205,
            tip = "The picture in front of the heading line. An icon costs about 50 of the 700 characters.",
            onPick = function(id) ui.iconValue = id; SetLook() end })
        T.SetDrop(ui.iconSize, { value = ui.sizeValue, choices = ICON_SIZES, allId = false, min = 140, prefix = "Size: ",
            tip = "How big the icon is drawn in the mail: Small, Medium or Large.",
            onPick = function(id) ui.sizeValue = id; SetLook() end })
        ui.iconSize:SetHidden(ui.iconValue == "none")
    end
    SetLook()
    local function SetZone()
        GT.Theme.SetDrop(ui.zone, { value = ui.zoneValue, choices = ZONE_CHOICES, allId = false, min = 180,
            tip = "Written after each time in the mail (8 PM Central). Use the zone the sesh page showed the times in.",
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
        ui.text = Label("$(parent)Text", win, "", T.FONT_BODY, T.TEXT)
        ui.text:SetWidth(440 - 32)
        ui.text:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 50)
        ui.open = T.Button("$(parent)Open", win, "Open", function() self:AnswerMailReminder("open") end,
            "Opens the Weekly mail view for this guild.", "main")
        ui.open:SetDimensions(100, 28)
        ui.open:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
        ui.skip = T.Button("$(parent)Skip", win, "Skip this time", function() self:AnswerMailReminder("skip") end,
            "No mail this time. The reminder comes back next time.")
        ui.skip:SetDimensions(150, 28)
        ui.skip:SetAnchor(RIGHT, ui.open, LEFT, -8, 0)
        ui.later = T.Button("$(parent)Later", win, "Later today", function() self:AnswerMailReminder("later") end,
            "Asks again in 2 hours.")
        ui.later:SetDimensions(130, 28)
        ui.later:SetAnchor(RIGHT, ui.skip, LEFT, -8, 0)
        self.remindUI = ui
    end
    ui.guildId = guildId
    local when = r.rep == "month" and "the events mail is due" or ("it's " .. DAY_LONG[(r.wday or 0) + 1])
    ui.text:SetText(string.format("Weekly events mail: %s. Time to send the events mail to %s.", when, U.GuildName(guildId)))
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
