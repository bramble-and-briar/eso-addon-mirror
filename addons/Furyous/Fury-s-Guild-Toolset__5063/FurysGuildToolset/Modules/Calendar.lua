-- Calendar tab. A month grid like the sesh calendar page, with each event's details on the right when
-- you hover or click it.

local GT = FurysGuildToolset
local U = GT.Util

local Cal = GT:RegisterModule("calendar", {
    defaults = {
        view = "month",       -- month / list
        show = "all",         -- all / one kind
        seshLinks = {},       -- [guildId] = the sesh calendar link (/link in Discord); the helper reads these
        pasted = {},          -- [tostring(guildId)] = { { s =, t =, allDay = }, ... } from Paste calendar
        motdBlock = {},       -- [tostring(guildId)] = the "Coming up" block this addon last put in the MOTD
    },
})
Cal.inner = {}   -- what the two Calendar files share
local I = Cal.inner

GT.Calendar = Cal
local STALE_HOURS = 2      -- the helper runs every 15 minutes; older than this = it isn't running
local MOTD_DAYS = 7
local MOTD_MAX_EVENTS = 4
local TONIGHT_BEFORE_H = 2 -- "Tonight" keeps events that started up to 2 hours ago

-- Kinds: a color each, found from words in the event's sesh channel and title. KINDS is the order
-- shown (legend, filter).
local KINDS = {
    { id = "pvp", hex = "FFA45C", label = GetString(SI_FURYSGUILDTOOLSET_CAL_KIND_PVP),
      words = { "pvp", "cyro*", "imperial city", "battleground*", "bg", "bgs", "ava", "keep", "keeps" } },
    { id = "trial", hex = "A08CFF", label = GetString(SI_FURYSGUILDTOOLSET_CAL_KIND_TRIAL),
      words = { "trial*", "raid*", "aetherian*", "hel ra", "sanctum", "maw", "halls of fab*", "asylum", "cloudrest",
                "sunspire", "kyne*", "rockgrove", "dread sail", "sanity*", "lucent", "ossein", "vas", "vss", "vka",
                "vrg", "vdsr", "vse", "vlc", "voc", "vcr", "vmol", "vhof", "vhrc", "vaa", "vso" } },
    { id = "dungeon", hex = "5CC2FF", label = GetString(SI_FURYSGUILDTOOLSET_CAL_KIND_DUNGEON),
      words = { "dungeon*", "fun run*", "pledge*", "dlc", "arena*", "maelstrom", "vateshran", "infinite archive", "vet hm",
                "moon hunter keep", "direfrost keep" } },
    { id = "social", hex = "5EE6A0", label = GetString(SI_FURYSGUILDTOOLSET_CAL_KIND_SOCIAL),
      words = { "party", "parties", "raffle*", "social*", "meeting*", "fashion", "housing", "fishing", "game", "games",
                "auction*", "lottery", "giveaway*", "tour", "tours", "hangout*", "celebration*", "contest*" } },
}

-- The order the words are looked for in: Trial, Dungeon, PvP, Social.
local KIND_CHECK = { KINDS[2], KINDS[3], KINDS[1], KINDS[4] }
local OTHER = { id = "other", hex = "B4B0D8", label = GetString(SI_FURYSGUILDTOOLSET_CAL_KIND_OTHER) }

local Trimmed = LibFury.Text.Trimmed

local function KindOf(ev)
    -- sesh feeds carry no channel, so the first line of the description counts too ("FRIDAY FUN RUN TRIAL").
    local first = (ev.d or ""):match("^[^\n]*") or ""
    -- everything that isn't a letter or digit becomes one space, so a word always has spaces around it
    local text = " " .. zo_strlower((ev.w or "") .. " " .. (ev.t or "") .. " " .. first):gsub("[%p%s%c]+", " ") .. " "
    for _, kind in ipairs(KIND_CHECK) do
        for _, word in ipairs(kind.words) do
            local stem = word:match("^(.-)%*$")
            local hit = stem and text:find(" " .. stem, 1, true) or not stem and text:find(" " .. word .. " ", 1, true)
            if hit then return kind end
        end
    end
    return OTHER
end

local function DayKey(ts) return os.date("%Y%m%d", ts) end

-- "8 PM", "8:30 PM": for text other people read, always with AM or PM.
local function ChatClock(ts)
    local text = GT.Theme.OsDate("%I:%M %p", ts):gsub("^0", ""):gsub(":00 ", " ")
    return text
end

-- The same on your own screen, or 20:00 with the 24-hour clock picked for all Fury addons.
local function ClockText(ts) return GT.Theme.Clock24() and GT.Theme.Time(ts) or ChatClock(ts) end

-- "Wed Dec 23"
local function DayText(ts)
    return (GT.Theme.OsDate("%a %b %d", ts):gsub(" 0", " "))
end

-- "in 2 h", "in 25 min", "started 10 min ago"
local function Relative(ts, now)
    local d = ts - now
    if d >= 0 then
        if d < 3600 then
            return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_IN_MIN), math.max(1, math.floor(d / 60)))
        end
        if d < 48 * 3600 then
            return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_IN_HOURS), math.floor(d / 3600 + 0.5))
        end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_IN_DAYS), math.floor(d / 86400 + 0.5))
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_STARTED_AGO), math.max(1, math.floor(-d / 60)))
end

-- Saved settings and the events

function Cal:Initialize(sv)
    self.sv = sv
    sv.seshLinks = sv.seshLinks or {}
    sv.pasted = sv.pasted or {}
    sv.motdBlock = sv.motdBlock or {}
end

function Cal:On() return GT.Events and GT.Events.sv and GT.Events.sv.enabled end

-- The guild shown: the saved one while you're in it, else the first with a sesh link, else the first.
function Cal:Guild()
    local ids = U.GetGuildIds()
    for _, id in ipairs(ids) do if id == self.sv.guild then return id end end
    for _, id in ipairs(ids) do if self.sv.seshLinks[id] then return id end end
    return ids[1]
end

function Cal:Feed(guildId)
    local feed = FurysGuildToolset.calendarFeed
    return feed and feed.guilds and feed.guilds[guildId], feed
end

-- Every event for a guild: the helper's, plus pasted ones it doesn't already have. Sorted by start.
-- Each: { s = start, e = end or nil, t = title, raw = title as sesh has it, d = description,
--         w = where (channel), u = link, allDay = true or nil, kind = KINDS entry, key = unique }
function Cal:EventsFor(guildId)
    if not guildId then return {} end
    self.cache = self.cache or {}
    local cached = self.cache[guildId]
    if cached then return cached end
    local list, seen = {}, {}
    local function Add(ev, pasted)
        if type(ev) ~= "table" or type(ev.s) ~= "number" or not ev.t then return end
        local key = ev.s .. "|" .. zo_strlower(ev.t)
        if seen[key] then return end
        seen[key] = true
        local E = GT.Events
        list[#list + 1] = { s = ev.s, e = ev.e, t = E.ShownName(ev.t), raw = ev.t, d = E.Shown(ev.d), w = ev.w and E.Shown(ev.w),
            u = ev.u, allDay = ev.allDay, pasted = pasted, id = ev.id,
            r = ev.r,
            key = key, kind = KindOf(ev) }
    end
    local g = self:Feed(guildId)
    if g and g.events then for _, ev in ipairs(g.events) do Add(ev) end end
    for _, ev in ipairs(self.sv.pasted[tostring(guildId)] or {}) do Add(ev, true) end
    table.sort(list, function(a, b) if a.s ~= b.s then return a.s < b.s end return a.t < b.t end)
    self.cache[guildId] = list
    return list
end

function Cal:Shown(ev)
    return self.sv.show == "all" or ev.kind.id == self.sv.show
end

-- The next event that hasn't ended (or started within the last 2 hours).
function Cal:NextEvent(guildId)
    local now = GetTimeStamp()
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if (ev.e or (ev.s + TONIGHT_BEFORE_H * 3600)) >= now and self:Shown(ev) then return ev end
    end
end

function Cal:Find(guildId, key)
    if not key then return nil end
    for _, ev in ipairs(self:EventsFor(guildId)) do if ev.key == key then return ev end end
end

-- The guild's time zone word for text other people read (the weekly mail template's, e.g. "Central").
function Cal:ZoneWord(guildId)
    local tpl = GT.Events.MailTemplate and GT.Events:MailTemplate(guildId)
    local zone = tpl and Trimmed(tpl.zone) or ""
    return zone ~= "" and (" " .. zone) or ""
end

-- forOthers: the time zone word goes behind it (guild chat, message of the day).
function Cal:WhenText(ev, guildId, forOthers)
    if ev.allDay then return DayText(ev.s) .. ", " .. GetString(SI_FURYSGUILDTOOLSET_CAL_ALL_DAY) end
    if forOthers then return DayText(ev.s) .. ", " .. ChatClock(ev.s) .. self:ZoneWord(guildId) end
    return DayText(ev.s) .. ", " .. ClockText(ev.s)
end

-- Month being looked at (this session only; opens on this month).
function Cal:Month()
    if not self.month then
        local t = os.date("*t", GetTimeStamp())
        self.month = { y = t.year, m = t.month }
    end
    return self.month
end

function Cal:StepMonth(delta)
    local mo = self:Month()
    local m = mo.m + delta
    local y = mo.y
    while m < 1 do m = m + 12; y = y - 1 end
    while m > 12 do m = m - 12; y = y + 1 end
    self.month = { y = y, m = m }
    self:UpdatePanel()
end

function Cal:GoToday()
    self.month = nil
    self:UpdatePanel()
end

-- The tab

Cal.columns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_DAY), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_DAY_TIP) },
    { title = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_TIME), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_TIME_TIP) },
    { title = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_EVENT), width = 380, tip = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_EVENT_TIP) },
    { title = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_KIND), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_KIND_TIP) },
    { title = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_WHERE), width = 200, tip = GetString(SI_FURYSGUILDTOOLSET_CAL_COL_WHERE_TIP) },
}

-- Called from Events:RegisterTab, so the tab sits between Events and Auto group.
function Cal:RegisterTab()
    GT.Report:RegisterTab({
        id = "calendar",
        title = GetString(SI_FURYSGUILDTOOLSET_CAL_TAB),
        tip = GetString(SI_FURYSGUILDTOOLSET_CAL_TAB_TIP),
        GetOffText = function() return GT:FeatureOffText(self:On(), GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)) end,
        about = { GetString(SI_FURYSGUILDTOOLSET_CAL_ABOUT_1), GetString(SI_FURYSGUILDTOOLSET_CAL_ABOUT_2) },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_CAL_NO_EVENTS_LIST),
        GetSummary = function() return self:Summary() end,
        GetRows = function() return self:Rows() end,
        columns = Cal.columns,
        footer = function() return self:Footer() end,
        GetExportLines = function() return self:ExportLines() end,
        SetPanelShown = function(shown, area) return self:PanelShown(shown, area) end,
    })
end

function Cal:Summary()
    if not self:On() then return "" end
    local guildId = self:Guild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local T = GT.Theme
    local g, feed = self:Feed(guildId)
    local parts = { "|c" .. T.HEX.TEXT .. U.GuildName(guildId) .. "|r" }
    if not self.sv.seshLinks[guildId] then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_CAL_NO_LINK)
    elseif not g then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_CAL_NOT_READ_YET)
    else
        local read = feed.read or 0
        local text = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_READ_AT), DayText(read) .. " " .. ClockText(read))
        if GetTimeStamp() - read > STALE_HOURS * 3600 then
            text = "|c" .. T.HEX.WARN .. text .. "  " .. GetString(SI_FURYSGUILDTOOLSET_CAL_HELPER_STALE) .. "|r"
        end
        parts[#parts + 1] = text
        if g.err and g.err ~= "" then
            parts[#parts + 1] = "|c" .. T.HEX.BAD .. string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_LAST_ERROR), g.err) .. "|r"
        end
        if feed.signin == "expired" then
            parts[#parts + 1] = "|c" .. T.HEX.WARN .. GetString(SI_FURYSGUILDTOOLSET_CAL_SIGNIN_EXPIRED) .. "|r"
        end
    end
    local nextEv = self:NextEvent(guildId)
    if nextEv then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_NEXT), nextEv.t, Relative(nextEv.s, GetTimeStamp()))
    end
    return table.concat(parts, "   ")
end

-- List view: every event from today on (and the last 7 days, dimmed).
function Cal:Rows()
    if not self:On() then return {} end
    local guildId = self:Guild()
    local now = GetTimeStamp()
    local rows = {}
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if self:Shown(ev) and ev.s >= now - 7 * 86400 then
            local past = (ev.e or ev.s) < now
            local function Dim(text) return past and ("|c" .. GT.Theme.HEX.MUTED .. text .. "|r") or text end
            local where = ev.w or ""
            if not ev.w and ev.pasted then where = GetString(SI_FURYSGUILDTOOLSET_CAL_FROM_PASTE) end
            rows[#rows + 1] = { cells = {
                Dim(DayText(ev.s)),
                Dim(ev.allDay and GetString(SI_FURYSGUILDTOOLSET_CAL_ALL_DAY) or ClockText(ev.s)),
                Dim(ev.t),
                "|c" .. ev.kind.hex .. ev.kind.label .. "|r",
                Dim(where),
            } }
        end
    end
    return rows
end

function Cal:ExportLines()
    local lines = { "Day\tTime\tEvent\tKind\tWhere" }
    for _, ev in ipairs(self:EventsFor(self:Guild())) do
        if self:Shown(ev) then
            lines[#lines + 1] = table.concat({ os.date("%Y-%m-%d", ev.s), ev.allDay and "" or os.date("%H:%M", ev.s), ev.t, ev.kind.label,
                    ev.w or "" },
                "\t")
        end
    end
    return lines
end

function Cal:Footer()
    if not self:On() then return {} end
    local Report = GT.Report
    local views = {
        { id = "month", label = GetString(SI_FURYSGUILDTOOLSET_CAL_VIEW_MONTH) },
        { id = "list", label = GetString(SI_FURYSGUILDTOOLSET_CAL_VIEW_LIST) },
    }
    local shows = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_CAL_SHOW_ALL) } }
    local sorted = {}
    for _, k in ipairs(KINDS) do sorted[#sorted + 1] = { id = k.id, label = k.label } end
    sorted[#sorted + 1] = { id = OTHER.id, label = OTHER.label }
    table.sort(sorted, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    for _, s in ipairs(sorted) do shows[#shows + 1] = s end
    local footer = {
        Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_VIEW_2), views, self.sv.view == "list" and "list" or "month",
            GetString(SI_FURYSGUILDTOOLSET_CAL_VIEW_TIP), function(id) self.sv.view = id end),
        Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_CAL_SHOW), shows, self.sv.show or "all",
            GetString(SI_FURYSGUILDTOOLSET_CAL_SHOW_TIP), function(id) self.sv.show = id; self.selected = nil end),
    }
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do guilds[#guilds + 1] = { id = id, label = U.GuildName(id) } end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    if #guilds > 0 then
        footer[#footer + 1] = Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), guilds, self:Guild(),
            GetString(SI_FURYSGUILDTOOLSET_CAL_GUILD_TIP), function(id) self.sv.guild = id; self.selected = nil; self.hover = nil end)
    end
    -- A to Z.
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_TIP),
        fn = function() self:AskPaste() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK_TIP),
        fn = function() self:AskLink() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT_TIP),
        fn = function() self:PostTonight() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD_TIP),
        fn = function() self:AskMotd() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_WEEKLY_MAIL),
        tip = GetString(SI_FURYSGUILDTOOLSET_CAL_WEEKLY_MAIL_TIP), fn = function() self:WeeklyMail() end }
    return footer
end

-- Actions

function Cal:Chosen()
    local guildId = self:Guild()
    return self:Find(guildId, self.selected) or self:NextEvent(guildId), guildId
end

function Cal:Changed()
    self.cache = nil
    self:UpdatePanel()
end

-- Sesh link: kept per guild; the helper reads it from the saved settings, which the game writes
-- at logout or /reloadui (so a reload, asked first, gets it to the helper sooner).
function Cal:AskLink()
    local guildId = self:Guild()
    if not guildId then U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD)) return end
    FurysGuildToolset_EventsInputLineBox:SetMaxInputChars(1000)
    GT.Events:OpenInput({
        title = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_LINK_TITLE), U.GuildName(guildId)),
        hint = GetString(SI_FURYSGUILDTOOLSET_CAL_LINK_HINT),
        okLabel = GetString(SI_SAVE),
        okTip = GetString(SI_FURYSGUILDTOOLSET_CAL_LINK_OK_TIP),
        singleLine = true,
        defaultText = "https://sesh.fyi/...",
        text = self.sv.seshLinks[guildId] or "",
        onOk = function(text)
            text = Trimmed(text):gsub("^webcal://", "https://")
            if text ~= "" and not text:find("^https?://") then
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_LINK_BAD))
                return false
            end
            self.sv.seshLinks[guildId] = text ~= "" and text or nil
            U.Print(GetString(text ~= "" and SI_FURYSGUILDTOOLSET_CAL_LINK_SAVED or SI_FURYSGUILDTOOLSET_CAL_LINK_REMOVED),
                U.GuildName(guildId))
            self:Changed()
            if text ~= "" then
                zo_callLater(function()
                    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CAL_RELOAD_TITLE), GetString(SI_FURYSGUILDTOOLSET_CAL_RELOAD_TEXT),
                        GetString(SI_FURYSGUILDTOOLSET_CAL_RELOAD_YES), function() ReloadUI("ingame") end)
                end, 200)
            end
        end,
    })
end

-- Paste calendar: the copy from the sesh calendar page, as the weekly mail reads it.
function Cal:AskPaste()
    local guildId = self:Guild()
    if not guildId then U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD)) return end
    GT.Events:OpenInput({
        title = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_TITLE), U.GuildName(guildId)),
        hint = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_HINT),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_OK),
        okTip = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_OK_TIP),
        onOk = function(text) self:ReadPaste(guildId, text) end,
    })
end

-- "7:30 PM" as hour and minute on the 24 hour clock, or nil.
local function ClockOf(time)
    local h, mi, ap = time:match("^(%d+):?(%d*) ([AP])M$")
    h = tonumber(h)
    if not h then return nil end
    if ap == "P" and h < 12 then
        h = h + 12
    elseif ap == "A" and h == 12 then
        h = 0
    end
    return h, tonumber(mi) or 0
end

function Cal:ReadPaste(guildId, text)
    local key = tostring(guildId)
    if Trimmed(text) == "" then
        self.sv.pasted[key] = nil
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_CLEARED))
        self:Changed()
        return
    end
    local today = GT.Events.MailToday()
    local list = GT.Events.ParseCalendar(text, today)
    local out = {}
    for _, ev in ipairs(list) do
        local hour, minute, allDay = 12, 0, true
        local time = ev.time and GT.Events.MailTimeOf(ev.time)
        local h, mi
        if time then
            h, mi = ClockOf(time)
        end
        if h then
            hour, minute, allDay = h, mi, nil
        end
        out[#out + 1] = { s = os.time({ year = ev.y, month = ev.m, day = ev.d, hour = hour, min = minute, sec = 0 }), t = ev.title,
            allDay = allDay }
    end
    if #out == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS_FOUND_IN_THE_PASTE)) return false end
    self.sv.pasted[key] = out
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_READ), #out, U.GuildName(guildId))
    self:Changed()
end

-- The event in guild chat: "Wednesday Training Trial: Wed Dec 23, 8 PM Central (in 2 h)". You press Enter.
function Cal:PostEvent()
    local ev, guildId = self:Chosen()
    if not ev then return end
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_CHAT_EVENT), ev.t, self:WhenText(ev, guildId, true),
        Relative(ev.s, GetTimeStamp()))
    GT.GuildInfo:PutInChat(guildId, text)
end

-- Tonight's events in one guild chat line.
function Cal:PostTonight()
    local guildId = self:Guild()
    if not guildId then return end
    local now = GetTimeStamp()
    local todayKey = DayKey(now)
    local parts = {}
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if DayKey(ev.s) == todayKey and ev.s >= now - TONIGHT_BEFORE_H * 3600 then
            parts[#parts + 1] = ev.allDay and ev.t
                or string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT_ITEM), ev.t, ChatClock(ev.s) .. self:ZoneWord(guildId))
        end
    end
    if #parts == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_NOTHING_TONIGHT), U.GuildName(guildId))
        return
    end
    GT.GuildInfo:PutInChat(guildId,
        string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT_LINE), U.GuildName(guildId), table.concat(parts, "; ")))
end

-- Discord shows <t:...> codes in each reader's own time zone.
function Cal:CopyEventForDiscord()
    local ev = self:Chosen()
    if not ev then return end
    local lines = { "**" .. ev.raw .. "**" }
    if ev.allDay then
        lines[#lines + 1] = string.format("<t:%d:D>", ev.s)
    else
        lines[#lines + 1] = string.format("<t:%d:F> (<t:%d:R>)", ev.s, ev.s)
    end
    if ev.u and ev.u ~= "" then lines[#lines + 1] = ev.u end
    local Report = GT.Report
    Report.exportParts = { table.concat(lines, "\n") }
    Report.exportCopy = nil
    Report.exportTitle = GetString(SI_LIBFURY_W_COPY_FOR_DISCORD)
    Report.exportTitles = nil
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
end

-- Sign-ups live on the Events tab: it reads the sesh post you paste there. Open in Events fills the
-- Events tab with the event (name, time, description) instead of opening the paste box.
function Cal:OpenInEvents()
    local ev = self:Chosen()
    if not ev then return end
    local E = GT.Events
    local desc = {}
    for line in ((ev.d or ""):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
        line = Trimmed(line)
        if line ~= "" then desc[#desc + 1] = line end
    end
    -- 2026-12-23: the helper reads the sign-ups from sesh with your sesh sign-in. They are written as
    -- a sesh-style sheet and read by the Events tab's own paste reader, so the tab works exactly as
    -- after a paste (matching names to @accounts, Invite, Fill).
    if type(ev.r) == "table" and #ev.r > 0 then
        local lines = { ev.raw, "Time", "<t:" .. ev.s .. ":F>", "" }
        for _, role in ipairs(ev.r) do
            local count = #(role.p or {})
            lines[#lines + 1] = (role.l or 0) > 0 and string.format("%s (%d/%d)", role.n or "", count, role.l)
                or string.format("%s (%d)", role.n or "", count)
            for _, name in ipairs(role.p or {}) do lines[#lines + 1] = name end
        end
        E:ReadPaste(table.concat(lines, "\n"))
        if E.sv.event and E.ShownName(E.sv.event.title) == ev.t then
            E.sv.event.desc = desc
            E.sv.event.calendarStart = ev.s
            E.sv.event.zone = self:ZoneWord(self:Guild())
            E.cache = nil
            GT.Report:RefreshIfShown()
        end
        return
    end
    E.sv.event = { title = ev.raw, time = "<t:" .. ev.s .. ":F>", sections = {}, desc = desc, requirements = {},
        pastedAt = GetTimeStamp(), sesh = true, calendarStart = ev.s, zone = self:ZoneWord(self:Guild()) }
    E.cache = nil
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_SIGN_UPS_FOR), ev.t)
    GT.Report:Show("events")
end

function Cal:InviteSignedUp()
    local ev = self:Chosen()
    if not ev then return end
    local loaded = GT.Events.sv.event
    if loaded and loaded.title and zo_strlower(Trimmed(GT.Events.ShownName(loaded.title))) == zo_strlower(Trimmed(ev.t)) then
        GT.Report:Show("events")
        GT.Events:InviteOnline()
    else
        self:OpenInEvents()
    end
end

-- The weekly guild mail: the next 7 days written as the sesh calendar page copy, into the Guild
-- mail section's paste box. The mail is built from it there; Send still asks first.
function Cal:WeeklyMail()
    local guildId = self:Guild()
    if not guildId then return end
    local now = GetTimeStamp()
    local t = os.date("*t", now)
    local from = os.time({ year = t.year, month = t.month, day = t.day, hour = 0 })
    local to = from + 8 * 86400
    local lines, lastDay, count = { tostring(t.day) }, DayKey(now), 0
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if ev.s >= from and ev.s < to then
            local k = DayKey(ev.s)
            if k ~= lastDay then
                lines[#lines + 1] = tostring(tonumber(os.date("%d", ev.s)))
                lastDay = k
            end
            lines[#lines + 1] = ev.t
            if not ev.allDay then
                lines[#lines + 1] = (os.date("%I:%M %p", ev.s):gsub("^0", ""):gsub(":00 ", " "))
            end
            count = count + 1
        end
    end
    if count == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_NOTHING_THIS_WEEK), U.GuildName(guildId))
        return
    end
    local E = GT.Events
    local m = E:MailSV()
    m.guild = guildId
    m.paste = table.concat(lines, "\n")
    GT.sv.commSection = "mail"
    GT.Report:Show("crier")
    E:MailFillBoxes()
    E:MailRead(true)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_MAIL_FILLED), count)
end

-- Message of the day: a short "Coming up" block. The block this addon wrote last time is replaced;
-- the rest of the message stays. Asks first and shows the whole new message.
function Cal:MotdBlock(guildId)
    local now = GetTimeStamp()
    local lines = { GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD_HEAD) }
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if ev.s >= now - TONIGHT_BEFORE_H * 3600 and ev.s < now + MOTD_DAYS * 86400 then
            lines[#lines + 1] = self:WhenText(ev, guildId, true) .. " - " .. ev.t
            if #lines > MOTD_MAX_EVENTS then break end
        end
    end
    if #lines == 1 then return nil end
    return table.concat(lines, "\n")
end

function Cal:AskMotd()
    local guildId = self:Guild()
    if not guildId then return end
    if not DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SET_MOTD) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_CHANGE), U.GuildName(guildId),
            GetString("SI_GUILDPERMISSION", GUILD_PERMISSION_SET_MOTD))
        return
    end
    local block = self:MotdBlock(guildId)
    if not block then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_NOTHING_THIS_WEEK), U.GuildName(guildId))
        return
    end
    local key = tostring(guildId)
    local old = GetGuildMotD(guildId)
    local last = self.sv.motdBlock[key]
    local new
    local at = last and last ~= "" and old:find(last, 1, true)
    if at then
        new = old:sub(1, at - 1) .. block .. old:sub(at + #last)
    else
        new = Trimmed(old) ~= "" and (Trimmed(old) .. "\n\n" .. block) or block
    end
    if ZoUTF8StringLength(new) > MAX_GUILD_MOTD_LENGTH then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD_TOO_LONG), ZoUTF8StringLength(new), MAX_GUILD_MOTD_LENGTH)
        return
    end
    if new == old then U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTHING_CHANGED)) return end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD_TITLE),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD_TEXT), U.GuildName(guildId), new),
        GetString(SI_SAVE), function()
            SetGuildMotD(guildId, new)
            self.sv.motdBlock[key] = block
            U.Print(GetString(SI_FURYSGUILDTOOLSET_SAVED_FOR), GetString(SI_FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY), U.GuildName(guildId))
        end)
end

I.KINDS, I.OTHER, I.DayKey, I.ClockText, I.Relative = KINDS, OTHER, DayKey, ClockText, Relative
