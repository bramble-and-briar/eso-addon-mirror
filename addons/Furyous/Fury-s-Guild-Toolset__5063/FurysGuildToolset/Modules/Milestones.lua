-- Member anniversaries (1.34.0): notices when a member of a guild you get alerts from reaches
-- 30, 90 or 365 days in the guild (your own list), and puts a congratulations in that guild's
-- chat box for you to press Enter. The addon can't send chat; nothing is posted by itself.
--
-- The join date comes from roster history (the Members tab's "Time in guild"), so it only
-- knows members whose join is in the roster history LibHistoire has saved. A milestone only
-- counts on the day it happens or up to GRACE_DAYS later, so turning this on doesn't bring up
-- every old anniversary at once. Each one is offered once.
--
-- 2026.12.10.04 (Albert): a member stays on the waiting list until your own line naming them
-- shows up in that guild's chat. Filling the chat box takes nobody off (Esc keeps them), and the
-- game is asked to save right away, so a crash afterwards can't bring the name back.

local GT = FurysGuildToolset
local U = GT.Util

local Milestones = GT:RegisterModule("milestones", {})
GT.Milestones = Milestones

local DAY = 86400
local YEAR_DAYS = 365
local GRACE_DAYS = 3            -- a milestone missed for up to this many days still counts
local WAIT_KEEP_DAYS = 7        -- a congratulation you haven't said yet is dropped after this
local CHECK_MS = 10 * 60 * 1000 -- look again every 10 minutes
local CHAT_GAP_S = 60           -- a minute between two congratulations put in chat by themselves
local LINK_TYPE = "furygmt"     -- the same chat link type as Recruit (Recruit:OnLink passes these on)

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}


local TEXT = GetString(SI_FURYSGUILDTOOLSET_HAPPY_TIME_IN_GUILD_MEMBER_THANKS)

Milestones.defaults = {
    enabled = false,        -- every feature starts turned off on a new install (Albert's rule)
    days = "30, 90, 365",   -- milestones in days
    yearly = true,          -- also every full year after the first
    onlyOnline = true,      -- offer it only while the member is online (they see guild chat then)
    autoChat = true,        -- put it in the chat box by itself when you aren't typing
    ding = false,           -- 2026.12.09.08: a sound with each notice (new option, off until you turn it on)
    text = TEXT,
    done = {},              -- ["guildId:@name:days"] = when it was offered
    waiting = {},           -- ["guildId:@name:days"] = { guildId =, name =, days =, at = }
}

-- 2026.12.20.06 (Albert): each guild has its own days, yearly and message (Guild rules page).
-- A guild starts from the values above, so what you had before carries over to every guild.
Milestones.guildKeys = { "days", "yearly", "text" }

function Milestones:G(guildId) return GT:GuildSettings(self, guildId) end

function Milestones:Initialize(sv)
    self.sv = sv
    self.lastChat = 0
    self.toldNow = {}       -- 2026.12.09.08: members already named in a notice since this login
    self.pending = {}       -- members waiting to go in the next notice line
    self.filled = {}        -- 2026.12.10.04: put in the chat box by itself this login (not again)
    self:Prune()
    if not sv.enabled then return end
    self:UpdateListener()
    EVENT_MANAGER:RegisterForUpdate("FurysGuildToolset_Milestones", CHECK_MS, function() self:Check() end)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Milestones", EVENT_GUILD_MEMBER_PLAYER_STATUS_CHANGED, function(_, guildId, name, oldStatus, newStatus)
        -- 2026.12.08.01: only for a member whose congratulations are waiting. Status changes come in
        -- all day in a big guild, and each one used to start a 5 second timer of its own.
        local waiting = false
        for _, entry in pairs(self.sv.waiting) do
            if entry.guildId == guildId and entry.name == name then waiting = true break end
        end
        if not waiting then return end
        -- 2026.12.11.13 (Albert): the Members tab button and the Command Center tile show who on
        -- the list is online, so they are drawn again when one of them logs in or out.
        if (oldStatus == PLAYER_STATUS_OFFLINE) ~= (newStatus == PLAYER_STATUS_OFFLINE) then
            if self.onChanged then self.onChanged() end
            GT.Report:RefreshIfShown()
        end
        if newStatus ~= PLAYER_STATUS_OFFLINE then zo_callLater(function() self:Offer(guildId, name) end, 5000) end
    end)
end

function Milestones:OnPlayerActivated()
    if not self.sv.enabled then return end
    -- The roster and the Members tab's join dates are ready by then.
    zo_callLater(function() self:Check() end, 15000)
end

-- 2026.12.10.04: your own guild chat line confirms a congratulation. The listener only runs
-- while someone is waiting.
local CHAT_EVENT = "FurysGuildToolset_MilestonesChat"

function Milestones:UpdateListener()
    local any = self.sv.enabled and next(self.sv.waiting) ~= nil
    if any == (self.listening or false) then return end
    self.listening = any
    if any then
        EVENT_MANAGER:RegisterForEvent(CHAT_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, function(_, channelType, _, text, _, fromDisplayName)
            if fromDisplayName ~= GetDisplayName() then return end
            self:OnOwnLine(channelType, text)
        end)
    else
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
    end
end

-- Marks done every waiting member of that guild whose @name is in your line.
function Milestones:OnOwnLine(channelType, text)
    local guildId
    for i, channel in ipairs(GUILD_CHANNELS) do
        if channel == channelType then guildId = GetGuildId(i) break end
    end
    if not guildId then return end
    local lower = zo_strlower(text or "")
    local now, changed = GetTimeStamp(), false
    for key, entry in pairs(self.sv.waiting) do
        if entry.guildId == guildId and lower:find(zo_strlower(entry.name), 1, true) then
            self.sv.waiting[key] = nil
            self.sv.done[key] = now
            changed = true
        end
    end
    if not changed then return end
    -- Written to disk now instead of at the next reload or logout.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave("FurysGuildToolset")
    self:UpdateListener()
    if self.onChanged then self.onChanged() end
    GT.Report:RefreshIfShown()
end

function Milestones:Prune()
    local now = GetTimeStamp()
    for key, at in pairs(self.sv.done) do
        if now - at > 400 * DAY then self.sv.done[key] = nil end
    end
    for key, w in pairs(self.sv.waiting) do
        if now - w.at > WAIT_KEEP_DAYS * DAY then self.sv.waiting[key] = nil end
    end
end

-- "30, 90, 365" -> { 30, 90, 365 } (that guild's own list)
function Milestones:DayList(guildId)
    local list, seen = {}, {}
    for word in tostring(self:G(guildId).days or ""):gmatch("%d+") do
        local n = tonumber(word)
        if n and n > 0 and not seen[n] then
            seen[n] = true
            list[#list + 1] = n
        end
    end
    table.sort(list)
    return list
end

-- "30 days", "1 year", "2 years"
local function TimeText(days)
    if days % YEAR_DAYS == 0 then
        local years = days / YEAR_DAYS
        return years == 1 and (GetString(SI_FURYSGUILDTOOLSET_N1_YEAR)) or string.format(GetString(SI_FURYSGUILDTOOLSET_YEARS), years)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_DAYS), days)
end
Milestones.TimeText = TimeText

local function GuildChannel(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return GUILD_CHANNELS[i] end
    end
end

local function Key(guildId, name, days)
    return string.format("%d:%s:%d", guildId, name, days)
end

function Milestones:Fill(w)
    local own = self:G(w.guildId).text
    local text = (own and own ~= "") and own or TEXT
    text = text:gsub("{guild}", function() return U.GuildName(w.guildId) end)
    text = text:gsub("{member}", function() return w.name end)
    text = text:gsub("{time}", function() return TimeText(w.days) end)
    return (text:gsub("{days}", function() return tostring(w.days) end))
end

local function IsOnline(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return false end
    local _, _, _, status = GetGuildMemberInfo(guildId, index)
    return status ~= PLAYER_STATUS_OFFLINE
end

-- Finds milestones reached in the last GRACE_DAYS days and offers them.
function Milestones:Check()
    if not self.sv.enabled then return end
    local members = GT:GetModule("members")
    local now = GetTimeStamp()
    local me = GetDisplayName()
    for _, guildId in ipairs(U.GetGuildIds()) do
        local info = GT:IsAlertGuild(guildId) and members.sv.rankInfo[guildId]
        local g = info and self:G(guildId)
        local dayList = info and self:DayList(guildId)
        for name, rec in pairs(info or {}) do
            if rec.joined and name ~= me and U.IsMember(guildId, name) then
                local age = now - rec.joined
                local marks = {}
                for _, d in ipairs(dayList) do marks[#marks + 1] = d end
                if g.yearly then
                    local years = math.floor(age / (YEAR_DAYS * DAY))
                    if years >= 1 then marks[#marks + 1] = years * YEAR_DAYS end
                end
                for _, d in ipairs(marks) do
                    local due = rec.joined + d * DAY
                    local key = Key(guildId, name, d)
                    if due <= now and now - due <= GRACE_DAYS * DAY and not self.sv.done[key] and not self.sv.waiting[key] then
                        self.sv.waiting[key] = { guildId = guildId, name = name, days = d, at = now }
                    end
                end
            end
        end
    end
    self:UpdateListener()
    self:OfferAll()
    GT.Report:RefreshIfShown()
end

function Milestones:OfferAll()
    for _, w in ipairs(self:WaitingList()) do self:Offer(w.guildId, w.name) end
end

-- Waiting congratulations, oldest first.
function Milestones:WaitingList()
    local list = {}
    for key, w in pairs(self.sv.waiting) do
        w.key = key
        list[#list + 1] = w
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.key < b.key
    end)
    return list
end

local function Link(label, ...)
    local data = table.concat({ LINK_TYPE, "congrats", ... }, ":")
    return string.format("|c" .. GT.Theme.HEX.BLUE .. "|H1:%s|h[%s]|h|r", data, label)
end

local MAX_LINKS = 3   -- 2026.12.09.08: links in one notice line; the rest are on the Members tab

local function Ding(self)
    if self.sv.ding then PlaySound(SOUNDS.NEW_NOTIFICATION) end
end

-- 2026.12.09.08: everyone offered within a second goes in one line, up to MAX_LINKS links you
-- click one at a time, with one ding. Each member is named once per login.
function Milestones:FlushNotice()
    self.flushQueued = false
    local list = {}
    for _, w in ipairs(self.pending) do
        if self.sv.waiting[w.key] then list[#list + 1] = w end
    end
    self.pending = {}
    if #list == 0 then return end
    Ding(self)
    if #list == 1 then
        local w = list[1]
        U.Tell("anniv", "imp", GetString(SI_FURYSGUILDTOOLSET_HAS_BEEN_IN_FOR), w.name, U.GuildName(w.guildId), TimeText(w.days), Link(GetString(SI_FURYSGUILDTOOLSET_SAY_CONGRATS), w.guildId, w.name, w.days))
        return
    end
    local links = {}
    for i = 1, math.min(#list, MAX_LINKS) do
        local w = list[i]
        links[i] = Link(string.format(GetString(SI_FURYSGUILDTOOLSET_IN_6), w.name, TimeText(w.days), U.GuildName(w.guildId)), w.guildId, w.name, w.days)
    end
    local more = #list > MAX_LINKS and string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_ON_THE_GUILD_TOOLSET), #list - MAX_LINKS) or ""
    U.Tell("anniv", "imp", GetString(SI_FURYSGUILDTOOLSET_ANNIVERSARIES_WAITING_CLICK_TO_SAY_CONGRATS), #list, table.concat(links, " "), more)
end

-- Offers this member's waiting milestone (the biggest, when several are waiting): in the chat
-- box when you aren't typing (Put it in the chat box by itself), otherwise in a notice line
-- with a link.
function Milestones:Offer(guildId, name)
    if not self.sv.enabled then return end
    local w
    for _, entry in pairs(self.sv.waiting) do
        if entry.guildId == guildId and entry.name == name and (not w or entry.days > w.days) then w = entry end
    end
    if not w then return end
    local online = IsOnline(guildId, name)
    if self.sv.onlyOnline and not online then return end
    local now = GetTimeStamp()
    -- 2026.12.09.09: named once per login, plus once more when someone first named while
    -- offline (Only while they're online turned off) logs in.
    local key = Key(guildId, name, w.days)
    local told = self.toldNow[key]
    -- 2026.12.10.04: put in the chat box by itself once per login. If you pressed Esc, they
    -- stay on the list and the Members tab; it doesn't come back every 10 minutes.
    if self.sv.autoChat and not self.filled[key] and online and not CHAT_SYSTEM:IsTextEntryOpen() and not IsUnitInCombat("player") and now - self.lastChat >= CHAT_GAP_S then
        Ding(self)
        self.toldNow[key] = "online"
        self:Say(w)
    elseif told ~= "online" and not (told == "offline" and not online) then
        w.key = key
        self.toldNow[key] = online and "online" or "offline"
        self.pending[#self.pending + 1] = w
        if not self.flushQueued then
            self.flushQueued = true
            zo_callLater(function() self:FlushNotice() end, 1000)
        end
    end
end

-- Puts the congratulation in the guild's chat box. 2026.12.10.04: nothing comes off the list
-- here; OnOwnLine does that when your line shows up in guild chat (every milestone of theirs
-- that was waiting, so one member gets one message).
function Milestones:Say(w)
    local channel = GuildChannel(w.guildId)
    if not channel then return end
    self.filled[Key(w.guildId, w.name, w.days)] = true
    self.lastChat = GetTimeStamp()
    GT.Theme.ChatThenGame(self:Fill(w), channel)   -- 2026.12.12.03: cursor away once sent or dropped
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CONGRATULATIONS_FOR_IN_ARE_IN_THE), w.name, TimeText(w.days), U.GuildName(w.guildId))
end

-- From the [Say congrats] link (Recruit:OnLink passes it here).
function Milestones:FromLink(guildId, name, days)
    local w = self.sv.waiting[Key(guildId, name, tonumber(days) or 0)]
    if not w then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_CONGRATULATION_WAS_ALREADY_SAID_OR))
        return
    end
    self:Say(w)
end

function Milestones:Dismiss(w)
    for key, entry in pairs(self.sv.waiting) do
        if entry.guildId == w.guildId and entry.name == w.name then
            self.sv.waiting[key] = nil
            self.sv.done[key] = GetTimeStamp()
        end
    end
    self:UpdateListener()
    if self.onChanged then self.onChanged() end
    GT.Report:RefreshIfShown()
end

-- Keybind and /gt congrats: the oldest waiting congratulation of someone online goes in the
-- chat box (2026.12.10.04: offline members are left alone).
function Milestones:SayNext()
    if not self.sv.enabled then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES_ARE_TURNED_OFF_TURN))
        return
    end
    local list = self:WaitingList()
    if #list == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_ANNIVERSARY_CONGRATULATIONS_ARE_WAITING))
        return
    end
    for _, w in ipairs(list) do
        if IsOnline(w.guildId, w.name) then
            self:Say(w)
            return
        end
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_ONE_WITH_AN_ANNIVERSARY_IS), #list)
end

function Milestones.KeyCongrats() Milestones:SayNext() end

-- 2026.12.11.13: whether a waiting member (an entry of WaitingList) is online now.
function Milestones:IsOnline(w) return IsOnline(w.guildId, w.name) end

-- 2026.12.11.13: how many members on the waiting list are online now.
function Milestones:OnlineCount(list)
    local n = 0
    for _, w in ipairs(list or self:WaitingList()) do
        if IsOnline(w.guildId, w.name) then n = n + 1 end
    end
    return n
end

-- The Members tab's footer button: a menu of the waiting congratulations.
function Milestones:FooterButton()
    if not self.sv.enabled then return nil end
    local list = self:WaitingList()
    if #list == 0 then return nil end
    -- 2026.12.11.13 (Albert): with someone on the list online, the label says how many and the
    -- button glows softly (Report window, action.glow) to draw the eye. Words too, not just light.
    local online = self:OnlineCount(list)
    local label = online > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_ANNIVERSARIES_ONLINE), #list, online)
        or string.format(GetString(SI_FURYSGUILDTOOLSET_ANNIVERSARIES), #list)
    return { label = label, main = true, glow = online > 0,
        tip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_REACHED_A_MILESTONE_IN),
        fn = function(button) self:ShowMenu(button) end }
end

-- 2026.12.10.04 (Albert): the Command Center tile opens the Members tab with this list showing.
function Milestones:ShowList()
    GT.Report:Show("members")
    zo_callLater(function()
        -- 2026.12.21.08: found by the button's own (translated) label, not the English word.
        local want = self:FooterButton()
        if not want then return end
        for _, button in ipairs(GT.Report.footerButtons or {}) do
            -- 2026.12.11.10: a button has no GetText of its own (UI error on the tile's Open list);
            -- its text is on its label.
            local label = button:GetLabelControl()
            if not button:IsHidden() and label and label:GetText() == want.label then
                self:ShowMenu(button)
                return
            end
        end
    end, 100)
end

function Milestones:ShowMenu(button)
    ClearMenu()
    -- 2026.12.09.09 (Albert): online members first, in green with "Online:" in front
    -- (never color alone); offline ones after them, dimmed.
    local online, offline = {}, {}
    for _, w in ipairs(self:WaitingList()) do
        local list = IsOnline(w.guildId, w.name) and online or offline
        list[#list + 1] = w
    end
    for _, w in ipairs(online) do
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_ONLINE_IN), w.name, TimeText(w.days), U.GuildName(w.guildId)), function() self:Say(w) end)
    end
    for _, w in ipairs(offline) do
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_IN_OFFLINE), w.name, TimeText(w.days), U.GuildName(w.guildId)), function() self:Say(w) end)
    end
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALL), function()
        for _, w in ipairs(self:WaitingList()) do self:Dismiss(w) end
    end)
    ShowMenu(button)
end

-- Settings ---------------------------------------------------------------------

function Milestones:BuildSettings(options)
    local sv, d = self.sv, self.defaults
    local controls = {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_MEMBER_OF_A_GUILD) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_MEMBER_ANNIVERSARIES), requiresReload = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_LOOKS_FOR_MILESTONES_AT_LOGIN_AND),
          getFunc = LibFury.SvGet(sv, "enabled"), setFunc = LibFury.SvSet(sv, "enabled"), default = d.enabled },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ONLY_WHILE_THEY_RE_ONLINE),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WAITS_UNTIL_THE_MEMBER_IS_ONLINE),
          getFunc = LibFury.SvGet(sv, "onlyOnline"), setFunc = LibFury.SvSet(sv, "onlyOnline"), default = d.onlyOnline,
          disabled = function() return not sv.enabled end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_PUT_IT_IN_THE_CHAT_BOX),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_THE_CONGRATULATION_GOES_STRAIGHT_INTO),
          getFunc = LibFury.SvGet(sv, "autoChat"), setFunc = LibFury.SvSet(sv, "autoChat"), default = d.autoChat,
          disabled = function() return not sv.enabled end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DING_WHEN_ONE_IS_WAITING),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_PLAYS_A_SHORT_SOUND_WITH_EACH),
          getFunc = LibFury.SvGet(sv, "ding"), setFunc = LibFury.SvSet(sv, "ding"), default = d.ding,
          disabled = function() return not sv.enabled end },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_6)),
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES), state = function() return sv.enabled end, controls = controls }
end

-- 2026.12.20.06 (Albert): one guild's days, yearly and message, inside that guild's box on the
-- Guild rules page ("Copy rules from another guild" copies them too).
function Milestones:BuildGuildSettings(controls, guildId)
    local sv, d = self.sv, self.defaults
    local g = self:G(guildId)
    local off = function() return not sv.enabled end
    controls[#controls + 1] = { type = "header", name = "Member anniversaries" }
    controls[#controls + 1] = { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MILESTONES_DAYS),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_DAYS_IN_THE_GUILD_SEPARATED_BY),
        getFunc = LibFury.SvGet(g, "days"), setFunc = LibFury.SvSet(g, "days"), default = d.days, disabled = off }
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_EVERY_YEAR_AFTER_THAT_TOO),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ALSO_2_YEARS_3_YEARS_AND),
        getFunc = LibFury.SvGet(g, "yearly"), setFunc = LibFury.SvSet(g, "yearly"), default = d.yearly, disabled = off }
    controls[#controls + 1] = { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MESSAGE), isMultiline = true, isExtraWide = true,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_MEMBER_THEIR_NAME_GUILD_THE_GUILD),
        getFunc = LibFury.SvGet(g, "text"), setFunc = LibFury.SvSet(g, "text"), default = d.text, disabled = off }
end
