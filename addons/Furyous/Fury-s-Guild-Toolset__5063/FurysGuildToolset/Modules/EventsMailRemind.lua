-- Weekly mail: the reminder that it is time to send it. See EventsMail.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Label = GT.Label
local I = Events.mailInner
local DAY_LONG, DaysIn, PrevMonth = I.DAY_LONG, I.DaysIn, I.PrevMonth

local REMIND_CHECK_MS = 60000          -- the reminder looks at the clock once a minute (only while one is set)
local LATER_SECONDS = 2 * 3600         -- "Later today"
local REMIND_EVENT = "FurysGuildToolset_EventsMailRemind"
local REMIND_LOGIN_EVENT = "FurysGuildToolset_EventsMailRemindLogin"

-- The reminder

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
        ui.skip = T.Button("$(parent)Skip", win, GetString(SI_FURYSGUILDTOOLSET_SKIP_THIS_TIME),
            function() self:AnswerMailReminder("skip") end,
            GetString(SI_FURYSGUILDTOOLSET_NO_MAIL_THIS_TIME_THE_REMINDER))
        ui.skip:SetDimensions(150, 28)
        ui.skip:SetAnchor(RIGHT, ui.open, LEFT, -8, 0)
        ui.later = T.Button("$(parent)Later", win, GetString(SI_FURYSGUILDTOOLSET_LATER_TODAY),
            function() self:AnswerMailReminder("later") end,
            GetString(SI_FURYSGUILDTOOLSET_ASKS_AGAIN_IN_2_HOURS))
        ui.later:SetDimensions(130, 28)
        ui.later:SetAnchor(RIGHT, ui.skip, LEFT, -8, 0)
        self.remindUI = ui
    end
    ui.guildId = guildId
    if r.rep == "month" then
        ui.text:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_WEEKLY_EVENTS_MAIL_THE_EVENTS_MAIL_IS_DUE), U.GuildName(guildId)))
    else
        ui.text:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_WEEKLY_EVENTS_MAIL_IT_S_DAY), DAY_LONG[(r.wday or 0) + 1],
            U.GuildName(guildId)))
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
