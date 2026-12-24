-- Calendar tab (2026.12.22.04, Albert: "scrape my sesh calendar for guild events and have them posted
-- to the guild toolset window and integrate with the weekly guild mail and such"). A month grid
-- like the sesh calendar page, with each event's details on the right when you hover or click it.
--
-- Where the events come from:
--   1. The Calendar helper (a small Windows tool, separate download, never in the addon zip). It
--      reads each guild's sesh calendar link from this addon's saved settings (seshLinks below),
--      downloads the sesh feed every 15 minutes and writes Data/Calendar.lua. The game reads that
--      file at login and at /reloadui, so it is FurysGuildToolset.calendarFeed here.
--   2. Paste calendar: the copy from the sesh calendar web page, read the same way as the weekly
--      guild mail's paste (Events.ParseCalendar). Kept per guild until you clear it.
-- Nothing here sends anything by itself: guild chat lines wait for your Enter, the Message of the
-- day and the weekly mail ask first. Part of Events, so it is off while Events is off.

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
GT.Calendar = Cal

local HELPER_URL = "https://github.com/AlbertHoffpauir/FurysGuildToolset/raw/main/downloads/FurysGuildToolsetCalendarHelper.zip"
local DETAIL_W = 330
local GAP = 3
local HEAD_H = 34          -- month name row
local DOW_H = 22           -- weekday names row
local SLOT_H = 19          -- one event line in a day box
local MAX_SLOTS = 4
local STALE_HOURS = 2      -- the helper runs every 15 minutes; older than this = it isn't running
local MOTD_DAYS = 7
local MOTD_MAX_EVENTS = 4
local TONIGHT_BEFORE_H = 2 -- "Tonight" keeps events that started up to 2 hours ago

-- Kinds: a color each, found from words in the event's sesh channel and title. KINDS is the order
-- shown (legend, filter). 2026.12.22.11 (Q218): whole words only ("ava" was found in "available",
-- "raid" in "afraid"), and trial and dungeon names are looked for before the PvP words, so
-- "Moon Hunter Keep" is a dungeon. "vet training trial" still reads as a trial, not a dungeon.
-- A word ending in "*" also matches longer words ("cyro*" = Cyrodiil, "aetherian*" = Aetherian Archive).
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

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local function KindOf(ev)
    -- sesh feeds carry no channel, so the first line of the description counts too ("FRIDAY FUN RUN TRIAL").
    local first = (ev.d or ""):match("^[^\n]*") or ""
    -- everything that isn't a letter or digit becomes one space, so a word always has spaces around it
    local text = " " .. zo_strlower((ev.w or "") .. " " .. (ev.t or "") .. " " .. first):gsub("[%p%s%c]+", " ") .. " "
    for _, kind in ipairs(KIND_CHECK) do
        for _, word in ipairs(kind.words) do
            local stem = word:match("^(.-)%*$")
            if stem then
                if text:find(" " .. stem, 1, true) then return kind end
            elseif text:find(" " .. word .. " ", 1, true) then
                return kind
            end
        end
    end
    return OTHER
end

local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local function DaysIn(y, m)
    if m == 2 and ((y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0) then return 29 end
    return MONTH_DAYS[m]
end

local function DayKey(ts) return os.date("%Y%m%d", ts) end

-- "8 PM", "8:30 PM"
local function ClockText(ts)
    local text = GT.Theme.OsDate("%I:%M %p", ts):gsub("^0", ""):gsub(":00 ", " ")
    return text
end

-- "Wed Dec 23"
local function DayText(ts)
    return (GT.Theme.OsDate("%a %b %d", ts):gsub(" 0", " "))
end

-- "in 2 h", "in 25 min", "started 10 min ago"
local function Relative(ts, now)
    local d = ts - now
    if d >= 0 then
        if d < 3600 then return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_IN_MIN), math.max(1, math.floor(d / 60))) end
        if d < 48 * 3600 then return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_IN_HOURS), math.floor(d / 3600 + 0.5)) end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_IN_DAYS), math.floor(d / 86400 + 0.5))
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_STARTED_AGO), math.max(1, math.floor(-d / 60)))
end

-- Saved settings and the events ------------------------------------------------------------------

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
-- Each: { s = start, e = end or nil, t = title, d = description, w = where (channel), u = link,
--         allDay = true or nil, kind = KINDS entry, key = unique }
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
        list[#list + 1] = { s = ev.s, e = ev.e, t = ev.t, d = ev.d, w = ev.w, u = ev.u, allDay = ev.allDay, pasted = pasted, id = ev.id, r = ev.r,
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
    local zone = tpl and Trim(tpl.zone) or ""
    return zone ~= "" and (" " .. zone) or ""
end

function Cal:WhenText(ev, guildId, withZone)
    if ev.allDay then return DayText(ev.s) .. ", " .. GetString(SI_FURYSGUILDTOOLSET_CAL_ALL_DAY) end
    return DayText(ev.s) .. ", " .. ClockText(ev.s) .. (withZone and self:ZoneWord(guildId) or "")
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

-- The panel (Month view) --------------------------------------------------------------------------

local function Label(name, parent, font, color)
    local T = GT.Theme
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T.FONT_BODY)
    T.Paint(label, color or T.TEXT)
    return label
end

local function Box(name, parent)
    local back = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    back:SetEdgeTexture("", 1, 1, 1, 0)
    back:SetCenterColor(0, 0, 0, 0)   -- a game backdrop starts solid white
    return back
end

local function HexColor(hex, a)
    local c = ZO_ColorDef:New(hex)
    local r, g, b = c:UnpackRGB()
    return r, g, b, a or 1
end

function Cal:BuildPanel(parent)
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CalendarPanel", parent, CT_CONTROL)
    local ui = { root = root, cells = {}, dows = {} }
    self.ui = ui

    -- Month row: < December 2026 > Today ... legend
    ui.prev = T.Button("$(parent)Prev", root, "<", function() self:StepMonth(-1) end, GetString(SI_FURYSGUILDTOOLSET_CAL_PREV_TIP))
    ui.prev:SetDimensions(36, 28)
    ui.prev:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 2)
    ui.title = Label("$(parent)Month", root, T.FONT_SECTION, T.VIOLET)
    ui.title:SetDimensions(220, 30)
    ui.title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    ui.title:SetAnchor(LEFT, ui.prev, RIGHT, 6, 0)
    ui.next = T.Button("$(parent)Next", root, ">", function() self:StepMonth(1) end, GetString(SI_FURYSGUILDTOOLSET_CAL_NEXT_TIP))
    ui.next:SetDimensions(36, 28)
    ui.next:SetAnchor(LEFT, ui.title, RIGHT, 6, 0)
    ui.today = T.Button("$(parent)Today", root, GetString(SI_FURYSGUILDTOOLSET_CAL_TODAY), function() self:GoToday() end, GetString(SI_FURYSGUILDTOOLSET_CAL_TODAY_TIP))
    ui.today:SetDimensions(90, 28)
    ui.today:SetAnchor(LEFT, ui.next, RIGHT, 10, 0)
    -- Legend, right to left so it ends at the grid's right edge.
    ui.legend = Label("$(parent)Legend", root, T.FONT_SMALL, T.SUB)
    local parts = {}
    for _, k in ipairs(KINDS) do parts[#parts + 1] = "|c" .. k.hex .. k.label .. "|r" end
    parts[#parts + 1] = "|c" .. OTHER.hex .. OTHER.label .. "|r"
    ui.legend:SetText(table.concat(parts, "   "))

    -- Weekday names, starting on Sunday like sesh. (The game's own weekday names exist only at
    -- character select, so they come from GT's language files.)
    local dowNames = { GetString(SI_FURYSGUILDTOOLSET_SUNDAY), GetString(SI_FURYSGUILDTOOLSET_MONDAY), GetString(SI_FURYSGUILDTOOLSET_TUESDAY),
        GetString(SI_FURYSGUILDTOOLSET_WEDNESDAY), GetString(SI_FURYSGUILDTOOLSET_THURSDAY), GetString(SI_FURYSGUILDTOOLSET_FRIDAY), GetString(SI_FURYSGUILDTOOLSET_SATURDAY) }
    for i = 1, 7 do
        local d = Label("$(parent)Dow" .. i, root, T.FONT_SMALL, T.BLUE)
        d:SetText(dowNames[i])
        ui.dows[i] = d
    end

    -- 42 day boxes (6 weeks), each with a day number and up to MAX_SLOTS event lines.
    ui.mark = T.Rect("$(parent)Mark", root, T.SELECT, DL_CONTROLS, 2)   -- under the chosen event line
    ui.mark:SetHidden(true)
    for i = 1, 42 do
        local cell = { slots = {} }
        cell.back = Box("$(parent)Cell" .. i, root)
        cell.num = Label("$(parent)Cell" .. i .. "Num", cell.back, T.FONT_SMALL, T.SUB)
        cell.num:SetAnchor(TOPLEFT, cell.back, TOPLEFT, 5, 2)
        cell.more = Label("$(parent)Cell" .. i .. "More", cell.back, T.FONT_SMALL, T.MUTED)
        cell.more:SetAnchor(TOPRIGHT, cell.back, TOPRIGHT, -5, 2)
        for s = 1, MAX_SLOTS do
            local slot = {}
            slot.bar = T.Rect("$(parent)Cell" .. i .. "Bar" .. s, cell.back, T.VIOLET, DL_CONTROLS, 3)
            slot.label = Label("$(parent)Cell" .. i .. "Ev" .. s, cell.back, T.FONT_SMALL, T.TEXT)
            slot.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            slot.label:SetMaxLineCount(1)
            slot.label:SetMouseEnabled(true)
            slot.label:SetHandler("OnMouseEnter", function() if slot.ev then self.hover = slot.ev; self:UpdateDetails() end end)
            slot.label:SetHandler("OnMouseExit", function() self.hover = nil; self:UpdateDetails() end)
            slot.label:SetHandler("OnMouseUp", function(_, button, upInside)
                if upInside and button == MOUSE_BUTTON_INDEX_LEFT and slot.ev then
                    self.selected = slot.ev.key
                    self:UpdatePanel()
                end
            end)
            cell.slots[s] = slot
        end
        ui.cells[i] = cell
    end

    -- Details on the right.
    local d = Box("$(parent)Details", root)
    ui.details = d
    d:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 2)
    d:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, 0)
    d:SetWidth(DETAIL_W)
    d:SetCenterColor(0, 0, 0, 0.35)   -- a dark shade over the window's worn texture, like the day boxes
    ui.dTitle = Label("$(parent)Title", d, T.FONT_HEADER, T.VIOLET)
    ui.dTitle:SetAnchor(TOPLEFT, d, TOPLEFT, 12, 10)
    ui.dTitle:SetWidth(DETAIL_W - 24)
    ui.dWhen = Label("$(parent)When", d, T.FONT_BODY, T.TEXT)
    ui.dWhen:SetAnchor(TOPLEFT, ui.dTitle, BOTTOMLEFT, 0, 6)
    ui.dWhen:SetWidth(DETAIL_W - 24)
    ui.dWhere = Label("$(parent)Where", d, T.FONT_SMALL, T.MUTED)
    ui.dWhere:SetAnchor(TOPLEFT, ui.dWhen, BOTTOMLEFT, 0, 4)
    ui.dWhere:SetWidth(DETAIL_W - 24)
    ui.dDesc = Label("$(parent)Desc", d, T.FONT_SMALL, T.SUB)
    ui.dDesc:SetAnchor(TOPLEFT, ui.dWhere, BOTTOMLEFT, 0, 8)
    ui.dDesc:SetWidth(DETAIL_W - 24)
    ui.dDesc:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ui.dDesc:SetMaxLineCount(10)
    ui.dSign = Label("$(parent)Sign", d, T.FONT_SMALL, T.SUB)
    ui.dSign:SetAnchor(TOPLEFT, ui.dDesc, BOTTOMLEFT, 0, 10)
    ui.dSign:SetWidth(DETAIL_W - 24)

    local function Btn(id, text, tip, fn, kind)
        local b = T.Button("$(parent)" .. id, d, text, fn, tip, kind)
        b:SetDimensions((DETAIL_W - 30) / 2, 30)
        return b
    end
    ui.bOpen = Btn("Open", GetString(SI_FURYSGUILDTOOLSET_CAL_OPEN_IN_EVENTS), GetString(SI_FURYSGUILDTOOLSET_CAL_OPEN_IN_EVENTS_TIP), function() self:OpenInEvents() end, "main")
    ui.bChat = Btn("Chat", GetString(SI_FURYSGUILDTOOLSET_CAL_POST_IN_GUILD_CHAT), GetString(SI_FURYSGUILDTOOLSET_CAL_POST_IN_GUILD_CHAT_TIP), function() self:PostEvent() end)
    ui.bDiscord = Btn("Discord", GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), GetString(SI_FURYSGUILDTOOLSET_CAL_COPY_FOR_DISCORD_TIP), function() self:CopyEventForDiscord() end)
    ui.bInvite = Btn("Invite", GetString(SI_FURYSGUILDTOOLSET_CAL_INVITE_SIGNED_UP), GetString(SI_FURYSGUILDTOOLSET_CAL_INVITE_SIGNED_UP_TIP), function() self:InviteSignedUp() end)
    ui.bDiscord:SetAnchor(BOTTOMLEFT, d, BOTTOMLEFT, 10, -10)
    ui.bInvite:SetAnchor(LEFT, ui.bDiscord, RIGHT, 10, 0)
    ui.bOpen:SetAnchor(BOTTOMLEFT, ui.bDiscord, TOPLEFT, 0, -8)
    ui.bChat:SetAnchor(LEFT, ui.bOpen, RIGHT, 10, 0)
    -- With no events yet: how to set it up.
    ui.bLink = Btn("Link", GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK), GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK_TIP), function() self:AskLink() end, "main")
    ui.bHelper = Btn("Helper", GetString(SI_FURYSGUILDTOOLSET_CAL_GET_HELPER), GetString(SI_FURYSGUILDTOOLSET_CAL_GET_HELPER_TIP), function() RequestOpenUnsafeURL(HELPER_URL) end)
    ui.bLink:SetAnchor(BOTTOMLEFT, d, BOTTOMLEFT, 10, -10)
    ui.bHelper:SetAnchor(LEFT, ui.bLink, RIGHT, 10, 0)

    root:SetHandler("OnRectChanged", function() if not root:IsHidden() then self:Layout() end end)
    ui.done = true
end

-- Places the day boxes for the panel's size: 5 or 6 weeks, as many event lines as fit.
function Cal:Layout()
    local ui = self.ui
    if not (ui and ui.done) then return end
    local w, h = ui.root:GetWidth(), ui.root:GetHeight()
    if w < 200 or h < 200 then return end
    local gridW = w - DETAIL_W - 14
    local cellW = math.floor((gridW - 6 * GAP) / 7)
    local weeks = self.weeks or 5
    local top = HEAD_H + DOW_H
    local cellH = math.floor((h - top - (weeks - 1) * GAP) / weeks)
    ui.legend:ClearAnchors()
    ui.legend:SetAnchor(RIGHT, ui.root, TOPLEFT, cellW * 7 + 6 * GAP, 17)
    for i = 1, 7 do
        local dow = ui.dows[i]
        dow:ClearAnchors()
        dow:SetAnchor(TOPLEFT, ui.root, TOPLEFT, (i - 1) * (cellW + GAP) + 5, HEAD_H)
        dow:SetDimensions(cellW - 8, DOW_H)
        dow:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    local slots = zo_clamp(math.floor((cellH - 22) / SLOT_H), 0, MAX_SLOTS)
    self.slotsShown = slots
    for i, cell in ipairs(ui.cells) do
        local row, col = math.floor((i - 1) / 7), (i - 1) % 7
        cell.back:ClearAnchors()
        cell.back:SetAnchor(TOPLEFT, ui.root, TOPLEFT, col * (cellW + GAP), top + row * (cellH + GAP))
        cell.back:SetDimensions(cellW, cellH)
        cell.back:SetHidden(row >= weeks)
        for s, slot in ipairs(cell.slots) do
            slot.bar:ClearAnchors()
            slot.bar:SetAnchor(TOPLEFT, cell.back, TOPLEFT, 4, 21 + (s - 1) * SLOT_H)
            slot.bar:SetDimensions(3, SLOT_H - 3)
            slot.label:ClearAnchors()
            slot.label:SetAnchor(TOPLEFT, cell.back, TOPLEFT, 10, 20 + (s - 1) * SLOT_H)
            slot.label:SetDimensions(cellW - 14, SLOT_H)
        end
    end
    self:FillGrid()
end

function Cal:FillGrid()
    local ui = self.ui
    local T = GT.Theme
    local guildId = self:Guild()
    local mo = self:Month()
    local first = os.date("*t", os.time({ year = mo.y, month = mo.m, day = 1, hour = 12 })).wday   -- 1 = Sunday
    local days = DaysIn(mo.y, mo.m)
    local weeks = math.ceil((first - 1 + days) / 7)
    if weeks ~= self.weeks then self.weeks = weeks; self:Layout(); return end
    ui.title:SetText(GT.Theme.OsDate("%B %Y", os.time({ year = mo.y, month = mo.m, day = 1, hour = 12 })))
    local todayKey = DayKey(GetTimeStamp())
    local byDay = {}
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if self:Shown(ev) then
            local k = DayKey(ev.s)
            byDay[k] = byDay[k] or {}
            table.insert(byDay[k], ev)
        end
    end
    local chosen = self.selected
    ui.mark:SetHidden(true)
    local slotsShown = self.slotsShown or 0
    for i, cell in ipairs(ui.cells) do
        local n = i - first + 1
        local inMonth = n >= 1 and n <= days
        local key = inMonth and string.format("%04d%02d%02d", mo.y, mo.m, n) or nil
        local isToday = key == todayKey
        local past = key and key < todayKey
        if inMonth then
            local cr, cg, cb = T.SELECT:UnpackRGB()
            cell.back:SetCenterColor(cr, cg, cb, past and 0.35 or 0.6)
            local er, eg, eb = (isToday and T.VIOLET or T.EDGE):UnpackRGB()
            cell.back:SetEdgeColor(er, eg, eb, isToday and 1 or 0.5)
            cell.back:SetEdgeTexture("", 1, 1, isToday and 2 or 1, 0)
        else
            cell.back:SetCenterColor(0, 0, 0, 0)
            cell.back:SetEdgeColor(0, 0, 0, 0)
        end
        cell.num:SetText(inMonth and tostring(n) or "")
        T.Paint(cell.num, isToday and T.VIOLET or (past and T.MUTED or T.SUB))
        local list = key and byDay[key] or {}
        for s, slot in ipairs(cell.slots) do
            local ev = s <= slotsShown and list[s] or nil
            -- The last line says "+N more" when more events than lines.
            if ev and s == slotsShown and #list > slotsShown then ev = nil end
            slot.ev = ev
            slot.bar:SetHidden(ev == nil)
            slot.label:SetHidden(ev == nil)
            if ev then
                slot.bar:SetColor(HexColor(ev.kind.hex))
                local time = ev.allDay and "" or (ClockText(ev.s) .. " ")
                slot.label:SetText(time .. ev.t)
                T.Paint(slot.label, past and T.MUTED or T.TEXT)
                if ev.key == chosen then
                    ui.mark:ClearAnchors()
                    ui.mark:SetAnchor(TOPLEFT, slot.label, TOPLEFT, -8, 0)
                    ui.mark:SetAnchor(BOTTOMRIGHT, slot.label, BOTTOMRIGHT, 2, 0)
                    ui.mark:SetParent(cell.back)
                    ui.mark:SetHidden(false)
                end
            end
        end
        local more = #list - (slotsShown > 0 and (#list > slotsShown and slotsShown - 1 or #list) or 0)
        cell.more:SetText(more > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_MORE), more) or "")
        if more > 0 then
            -- Hover on the day number shows the whole day.
            cell.more:SetMouseEnabled(true)
            local dayList = list
            GT.Report.SetTip(cell.more, function()
                local lines = {}
                for _, ev in ipairs(dayList) do lines[#lines + 1] = (ev.allDay and "" or (ClockText(ev.s) .. "  ")) .. ev.t end
                return table.concat(lines, "\n")
            end)
        end
    end
    self:UpdateDetails()
end

function Cal:UpdateDetails()
    local ui = self.ui
    if not (ui and ui.done) then return end
    local T = GT.Theme
    local guildId = self:Guild()
    local ev = self.hover or self:Find(guildId, self.selected)
    local hasAny = #self:EventsFor(guildId) > 0
    local link = guildId and self.sv.seshLinks[guildId]
    for _, b in ipairs({ ui.bOpen, ui.bChat, ui.bDiscord, ui.bInvite }) do b:SetHidden(not ev) end
    ui.bLink:SetHidden(ev ~= nil)
    ui.bHelper:SetHidden(ev ~= nil)
    if not ev then
        ui.dTitle:SetText(GetString(hasAny and SI_FURYSGUILDTOOLSET_CAL_PICK_AN_EVENT or SI_FURYSGUILDTOOLSET_CAL_NO_EVENTS_YET))
        ui.dWhen:SetText("")
        ui.dWhere:SetText("")
        ui.dDesc:SetText(hasAny and GetString(SI_FURYSGUILDTOOLSET_CAL_PICK_AN_EVENT_HINT)
            or GetString(link and SI_FURYSGUILDTOOLSET_CAL_SETUP_WAITING or SI_FURYSGUILDTOOLSET_CAL_SETUP_STEPS))
        ui.dSign:SetText("")
        return
    end
    ui.dTitle:SetText(ev.t)
    local when = self:WhenText(ev, guildId, false)
    if ev.e and not ev.allDay and ev.e > ev.s then
        when = when .. " - " .. ClockText(ev.e)
    end
    ui.dWhen:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_WHEN_YOUR_TIME), when, Relative(ev.s, GetTimeStamp())))
    local where = {}
    where[#where + 1] = "|c" .. ev.kind.hex .. ev.kind.label .. "|r"
    if ev.w and ev.w ~= "" then where[#where + 1] = ev.w end
    where[#where + 1] = GetString(ev.pasted and SI_FURYSGUILDTOOLSET_CAL_FROM_PASTE or SI_FURYSGUILDTOOLSET_CAL_FROM_SESH)
    ui.dWhere:SetText(table.concat(where, "  ·  "))
    ui.dDesc:SetText(ev.d or "")
    local sign = {}
    for _, role in ipairs(type(ev.r) == "table" and ev.r or {}) do
        local names = table.concat(role.p or {}, ", ")
        if (role.l or 0) > 0 then
            sign[#sign + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS_ROLE), role.n or "", #(role.p or {}), role.l, names)
        else
            sign[#sign + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS_ROLE_NO_LIMIT), role.n or "", #(role.p or {}), names)
        end
    end
    if #sign == 0 then sign[1] = GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS_HOW) end
    ui.dSign:SetText("|c" .. T.HEX.VIOLET .. GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS) .. "|r\n" .. table.concat(sign, "\n"))
end

-- A click redraws the window at once (the panel is filled again from PanelShown).
function Cal:UpdatePanel()
    GT.Report:Refresh()
end

function Cal:PanelShown(shown, area)
    if not shown or not self:On() or self.sv.view == "list" then
        if self.ui then self.ui.root:SetHidden(true) end
        self.hover = nil
        return false
    end
    if not self.ui then self:BuildPanel(area:GetParent()) end
    local root = self.ui.root
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    root:SetHidden(false)
    if not self.selected then
        local nextEv = self:NextEvent(self:Guild())
        self.selected = nextEv and nextEv.key
    end
    self:Layout()
    return true
end

-- The tab ------------------------------------------------------------------------------------------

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
        if GetTimeStamp() - read > STALE_HOURS * 3600 then text = "|c" .. T.HEX.WARN .. text .. "  " .. GetString(SI_FURYSGUILDTOOLSET_CAL_HELPER_STALE) .. "|r" end
        parts[#parts + 1] = text
        if g.err and g.err ~= "" then parts[#parts + 1] = "|c" .. T.HEX.BAD .. string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_LAST_ERROR), g.err) .. "|r" end
        if feed.signin == "expired" then parts[#parts + 1] = "|c" .. T.HEX.WARN .. GetString(SI_FURYSGUILDTOOLSET_CAL_SIGNIN_EXPIRED) .. "|r" end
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
            lines[#lines + 1] = table.concat({ os.date("%Y-%m-%d", ev.s), ev.allDay and "" or os.date("%H:%M", ev.s), ev.t, ev.kind.label, ev.w or "" }, "\t")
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
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_TIP), fn = function() self:AskPaste() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK_TIP), fn = function() self:AskLink() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT_TIP), fn = function() self:PostTonight() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_MOTD_TIP), fn = function() self:AskMotd() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CAL_WEEKLY_MAIL), tip = GetString(SI_FURYSGUILDTOOLSET_CAL_WEEKLY_MAIL_TIP), fn = function() self:WeeklyMail() end }
    return footer
end

-- Actions ------------------------------------------------------------------------------------------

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
            text = Trim(text):gsub("^webcal://", "https://")
            if text ~= "" and not text:find("^https?://") then
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_LINK_BAD))
                return false
            end
            self.sv.seshLinks[guildId] = text ~= "" and text or nil
            U.Print(GetString(text ~= "" and SI_FURYSGUILDTOOLSET_CAL_LINK_SAVED or SI_FURYSGUILDTOOLSET_CAL_LINK_REMOVED), U.GuildName(guildId))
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

function Cal:ReadPaste(guildId, text)
    local key = tostring(guildId)
    if Trim(text) == "" then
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
        if time then
            local h, mi, ap = time:match("^(%d+):?(%d*) ([AP])M$")
            h = tonumber(h)
            if h then
                if ap == "P" and h < 12 then h = h + 12 elseif ap == "A" and h == 12 then h = 0 end
                hour, minute, allDay = h, tonumber(mi) or 0, nil
            end
        end
        out[#out + 1] = { s = os.time({ year = ev.y, month = ev.m, day = ev.d, hour = hour, min = minute, sec = 0 }), t = ev.title, allDay = allDay }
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
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_CHAT_EVENT), ev.t, self:WhenText(ev, guildId, true), Relative(ev.s, GetTimeStamp()))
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
            parts[#parts + 1] = ev.allDay and ev.t or string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT_ITEM), ev.t, ClockText(ev.s) .. self:ZoneWord(guildId))
        end
    end
    if #parts == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_NOTHING_TONIGHT), U.GuildName(guildId)) return end
    GT.GuildInfo:PutInChat(guildId, string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_TONIGHT_LINE), U.GuildName(guildId), table.concat(parts, "; ")))
end

-- Discord shows <t:...> codes in each reader's own time zone.
function Cal:CopyEventForDiscord()
    local ev = self:Chosen()
    if not ev then return end
    local lines = { "**" .. ev.t .. "**" }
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

-- Sign-ups live on the Events tab: it reads the sesh post you paste there.
-- Albert 2026-12-22: Open in Events fills the Events tab with the event (name, time, description)
-- instead of opening the paste box. sesh's calendar feed carries no sign-ups, so the sheet starts
-- with no roles; Paste sign-ups on the Events tab reads the sesh post and replaces it.
function Cal:OpenInEvents()
    local ev = self:Chosen()
    if not ev then return end
    local E = GT.Events
    local desc = {}
    for line in ((ev.d or ""):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
        line = Trim(line)
        if line ~= "" then desc[#desc + 1] = line end
    end
    -- 2026-12-23 (Albert, Q213/Q214): the helper reads the sign-ups from sesh with your sesh sign-in.
    -- They are written as a sesh-style sheet and read by the Events tab's own paste reader, so the
    -- tab works exactly as after a paste (matching names to @accounts, Invite, Fill).
    if type(ev.r) == "table" and #ev.r > 0 then
        local lines = { ev.t, "Time", "<t:" .. ev.s .. ":F>", "" }
        for _, role in ipairs(ev.r) do
            local count = #(role.p or {})
            lines[#lines + 1] = (role.l or 0) > 0 and string.format("%s (%d/%d)", role.n or "", count, role.l) or string.format("%s (%d)", role.n or "", count)
            for _, name in ipairs(role.p or {}) do lines[#lines + 1] = name end
        end
        E:ReadPaste(table.concat(lines, "\n"))
        if E.sv.event and E.sv.event.title == ev.t then
            E.sv.event.desc = desc
            E.sv.event.calendarStart = ev.s
            E.sv.event.zone = self:ZoneWord(self:Guild())
            E.cache = nil
            GT.Report:RefreshIfShown()
        end
        return
    end
    E.sv.event = { title = ev.t, time = "<t:" .. ev.s .. ":F>", sections = {}, desc = desc, requirements = {},
        pastedAt = GetTimeStamp(), sesh = true, calendarStart = ev.s, zone = self:ZoneWord(self:Guild()) }
    E.cache = nil
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_PASTE_SIGN_UPS_FOR), ev.t)
    GT.Report:Show("events")
end

function Cal:InviteSignedUp()
    local ev = self:Chosen()
    if not ev then return end
    local loaded = GT.Events.sv.event
    if loaded and loaded.title and zo_strlower(Trim(loaded.title)) == zo_strlower(Trim(ev.t)) then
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
            if not ev.allDay then lines[#lines + 1] = (os.date("%I:%M %p", ev.s):gsub("^0", ""):gsub(":00 ", " ")) end
            count = count + 1
        end
    end
    if count == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_NOTHING_THIS_WEEK), U.GuildName(guildId)) return end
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
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_CHANGE), U.GuildName(guildId), GetString("SI_GUILDPERMISSION", GUILD_PERMISSION_SET_MOTD))
        return
    end
    local block = self:MotdBlock(guildId)
    if not block then U.Print(GetString(SI_FURYSGUILDTOOLSET_CAL_NOTHING_THIS_WEEK), U.GuildName(guildId)) return end
    local key = tostring(guildId)
    local old = GetGuildMotD(guildId)
    local last = self.sv.motdBlock[key]
    local new
    local at = last and last ~= "" and old:find(last, 1, true)
    if at then
        new = old:sub(1, at - 1) .. block .. old:sub(at + #last)
    else
        new = Trim(old) ~= "" and (Trim(old) .. "\n\n" .. block) or block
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
