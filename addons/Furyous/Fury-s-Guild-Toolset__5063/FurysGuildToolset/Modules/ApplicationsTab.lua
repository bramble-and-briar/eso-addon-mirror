-- Applications log: its view of the Recruit tab, with rows, menus, bottom buttons and settings. See Applications.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT:GetModule("recruit")
local I = Recruit.appInner
local Key, IsPending, LevelText, CanManage = I.Key, I.IsPending, I.LevelText, I.CanManage

-- st codes -> words. Status is always a word, never color alone.
local STATUS = {
    p = { word = GetString(SI_FURYSGUILDTOOLSET_PENDING),     color = "FFC857" },
    a = { word = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED),    color = "5EE6A0" },
    d = { word = GetString(SI_FURYSGUILDTOOLSET_DECLINED),    color = "FF6B86" },
    b = { word = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED), color = "FF6B86" },
    w = { word = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWN),   color = "8A86B0" },
    x = { word = GetString(SI_FURYSGUILDTOOLSET_EXPIRED),     color = "8A86B0" },
    j = { word = GetString(SI_FURYSGUILDTOOLSET_JOINED_INVITE), color = "5CC2FF" },
    i = { word = GetString(SI_FURYSGUILDTOOLSET_PENDING_INVITED), color = "FFC857" },   -- every invite you send, not only whisper ones
    n = { word = GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER), color = "8A86B0" },
    c = { word = GetString(SI_FURYSGUILDTOOLSET_INVITE_CANCELED), color = "8A86B0" },   -- you took the invite back
}
local SHOW = {
    { id = "pending", label = GetString(SI_FURYSGUILDTOOLSET_PENDING_FIRST) },
        { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_NEWEST_FIRST) },
    { id = "p", label = GetString(SI_FURYSGUILDTOOLSET_PENDING) }, { id = "a", label = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED) },
        { id = "d", label = GetString(SI_FURYSGUILDTOOLSET_DECLINED) },
    { id = "w", label = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWN) }, { id = "x", label = GetString(SI_FURYSGUILDTOOLSET_EXPIRED) },
        { id = "j", label = GetString(SI_FURYSGUILDTOOLSET_JOINED_INVITE) },
    { id = "i", label = GetString(SI_FURYSGUILDTOOLSET_PENDING_INVITED) }, { id = "n", label = GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER) },
        { id = "c", label = GetString(SI_FURYSGUILDTOOLSET_INVITE_CANCELED) },
}

-- Welcomes are for open, accepted and joined applications, not declined, withdrawn or expired.
local function WelcomeOK(r)
    return r ~= nil and (r.st == "p" or r.st == "a" or r.st == "j")
end

local function When(ts) return GT.Theme.OsDate("%b %d, ", ts) .. GT.Theme.Time(ts) end

local function StatusText(r, plain)
    local s = STATUS[r.st] or STATUS.p
    local text = s.word
    if r.st == "p" and r.exp then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_STATUS_TIME_LEFT), text, U.FormatDuration(r.exp - GetTimeStamp()))
    end
    if plain then return text end
    return "|c" .. s.color .. text .. "|r"
end

-- Opens the Toolset window on this view (status bar, chat link, Command Center).
function Recruit:ShowApps()
    if not self.sv.appLog then
        self:OpenGamePage(self:GuildId())
        return
    end
    self:SetView("apps")
    GT.Report:Show("recruit")
end

function Recruit:SetView(view)
    self.view = view
    self.sv.view = view   -- remembered between logins (List tab standard)
    -- Every view has the search box; Applications searches its own way.
    if self.tabDef then
        if view == "apps" then self.tabDef.searchable = true else self.tabDef.searchable = "rows" end
        -- Several applications can be picked and accepted together.
        self.tabDef.selectable = (view == "apps")
        self.tabDef.GetBulkItems = function(list) return self:AppBulkItems(list) end
    end
    GT.Report:Refresh()
end

-- The view

local function Matches(r, show, guildId, search)
    if not GT.Report.GuildShown(guildId, r.g) then return false end   -- several guilds
    local shown = show == "pending" or show == "all" or r.st == show
        or (show == "p" and IsPending(r)) or (show == "d" and r.st == "b")
    if not shown then return false end
    if search ~= "" then
        local hay = zo_strlower(table.concat({ r.n or "", r.c or "", r.m or "", r.by or "" }, " "))
        if not hay:find(search, 1, true) then return false end
    end
    return true
end

function Recruit:AppList()
    local sv = self.sv
    local search = zo_strlower(zo_strtrim(self.tabDef and self.tabDef.searchText or ""))
    local list = {}
    for _, r in pairs(sv.apps) do
        if Matches(r, sv.appShow, sv.appGuild, search) then list[#list + 1] = r end
    end
    local pendingFirst = sv.appShow == "pending"
    table.sort(list, function(a, b)
        local aw, bw = IsPending(a), IsPending(b)
        if pendingFirst and aw ~= bw then return aw end
        return (a.at or a.seen) > (b.at or b.seen)
    end)
    return list
end

function Recruit:AppSummary()
    local counts, total = {}, 0
    for _, r in pairs(self.sv.apps) do
        if GT.Report.GuildShown(self.sv.appGuild, r.g) then
            counts[r.st] = (counts[r.st] or 0) + 1
            total = total + 1
        end
    end
    local parts = {}
    for _, st in ipairs({ "a", "d", "b", "w", "x", "j", "n", "c" }) do
        if counts[st] then
            parts[#parts + 1] = string.format("%d %s", counts[st], U.Lower(STATUS[st].word))
        end
    end
    local where = GT.Report.GuildsText(self.sv.appGuild, GetString(SI_FURYSGUILDTOOLSET_ALL_YOUR_GUILDS))
    return string.format(GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_PENDING_IN_THE_LOG_LAST),
        where, (counts.p or 0) + (counts.i or 0), total, self.sv.appKeepDays, #parts > 0 and (": " .. table.concat(parts, ", ")) or "")
end

local function Fill(columns)
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    return math.max(120, 1140 - used)
end

function Recruit:AppColumns()
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 130 },
        { title = GetString(SI_LIBFURY_W_ACCOUNT), width = 170, tip = GetString(SI_FURYSGUILDTOOLSET_THE_ACCOUNT_THAT_APPLIED) },
        { title = GetString(SI_FURYSGUILDTOOLSET_CHARACTER), width = 160,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_CHARACTER_THEY_APPLIED_WITH) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LEVEL), width = 80,
            tip = GetString(SI_FURYSGUILDTOOLSET_CHAMPION_POINTS_OR_LEVEL_BELOW_50) },
        { title = GetString(SI_FURYSGUILDTOOLSET_APPLIED), width = 150,
            tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THEY_APPLIED_THE_GAME_GIVES) },
        { title = GetString(SI_FURYSGUILDTOOLSET_STATUS), width = 150,
            tip = GetString(SI_FURYSGUILDTOOLSET_PENDING_WITH_TIME_LEFT_ACCEPTED_DECLINED) },
        { title = GetString(SI_FURYSGUILDTOOLSET_BY), width = 130,
            tip = GetString(SI_FURYSGUILDTOOLSET_WHO_ACCEPTED_DECLINED_OR_BLACKLISTED_THEM) },
    }
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_APPLICATION_2), width = Fill(columns),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THEY_WROTE_FOR_A_WHISPER) }
    return columns
end

function Recruit:AppTip(r)
    if r.src == "w" or r.src == "i" then
        local lines = { r.n,
            string.format(GetString(r.src == "w" and SI_FURYSGUILDTOOLSET_WHISPERED_A_KEYWORD_YOU_INVITED_THEM_TIME
                    or SI_FURYSGUILDTOOLSET_YOU_INVITED_THEM_TIME),
                When(r.seen)) }
        if r.st ~= "i" then
            lines[#lines + 1] = StatusText(r, true) .. (r.done and (", " .. When(r.done)) or "")
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "\"" .. (r.m or "") .. "\""
        return table.concat(lines, "\n")
    end
    local lines = { string.format("%s, %s, %s", r.n, r.c or "?", LevelText(r)) }
    if r.cl and r.cl ~= 0 then
        lines[#lines + 1] = zo_strformat("<<1>>, <<2>>", GetClassName(GENDER_MALE, r.cl), GetAllianceName(r.al))
    end
    if r.ap then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ACHIEVEMENT_POINTS), LibFury.Num(r.ap))
    end
    lines[#lines + 1] = (r.times or 1) > 1
        and string.format(GetString(SI_FURYSGUILDTOOLSET_APPLIED_TIME_APPLIED_N_TIMES), When(r.at or r.seen), r.times)
        or string.format(GetString(SI_FURYSGUILDTOOLSET_APPLIED_TIME), When(r.at or r.seen))
    if r.st == "p" then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_EXPIRES_IN_TIME), U.FormatDuration((r.exp or 0) - GetTimeStamp()))
    else
        lines[#lines + 1] = (r.by and string.format(GetString(SI_FURYSGUILDTOOLSET_STATUS_BY_NAME), StatusText(r, true), r.by)
                or StatusText(r, true))
            .. (r.done and (", " .. When(r.done)) or "")
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = (r.m and r.m ~= "") and ("\"" .. r.m .. "\"") or GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGE)
    return table.concat(lines, "\n")
end

function Recruit:AppRows()
    self:AppScanAll()
    local rows = {}
    for _, r in ipairs(self:AppList()) do
        local text = (r.m and r.m ~= "") and Recruit.Short(r.m, 90)
            or (r.src == "i"
                and (r.by == GetDisplayName() and (GetString(SI_FURYSGUILDTOOLSET_YOU_INVITED_THEM_2))
                    or GetString(SI_FURYSGUILDTOOLSET_INVITED_2))
                or GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGE_2))
        -- A former member (gold, returning player icon; tooltip has their old rank).
        local members = GT:GetModule("members")
        local row = { cells = { U.GuildName(r.g), members:FormerName(r.g, r.n), r.c or "", LevelText(r), When(r.at or r.seen),
            StatusText(r),
            r.by or "", text },
            sortKeys = { [4] = (r.cp or 0) + (r.lv or 0), [5] = -(r.at or r.seen) },
            faded = not IsPending(r),
            onTop = self.sv.appShow == "pending" and IsPending(r),
            key = r.n .. "|" .. r.g, sel = { name = r.n, guildId = r.g },   -- Ctrl-click / Shift-click
            tooltip = self:AppTip(r) }
        local former = members:ReturningLine(r.g, r.n)
        if former then row.tooltip = row.tooltip .. "\n\n" .. former end
        rows[#rows + 1] = GT.Report.AddMenu(row, self:AppMenu(r))
    end
    return rows
end

-- What the "N selected" button offers for applications. list = { { name =,
-- guildId = }, ... }. Accept asks once with the names, then accepts them one at a time.
-- Declining stays one by one, because the game asks for a message and a blacklist tick each time.
function Recruit:AppBulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    local pending = {}
    for _, entry in ipairs(list) do
        local r
        for _, other in pairs(self.sv.apps) do
            if other.g == entry.guildId and other.n == entry.name then r = other break end
        end
        if r and r.st == "p" then pending[#pending + 1] = entry end
    end
    -- One welcome naming every picked application (one guild at a time: one chat box).
    local guildId, names = list[1] and list[1].guildId, {}
    for _, entry in ipairs(list) do
        if entry.guildId ~= guildId then names = nil break end
        if WelcomeOK(self:AppRecord(entry.guildId, entry.name)) then names[#names + 1] = entry.name end
    end
    if names and #names > 0 and self:HasWelcome(guildId) then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_TO_IN_GUILD_CHAT), #names),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_ONE_WELCOME_NAMING_THEM_ALL_IN), U.GuildName(guildId)),
            fn = function() self:AppWelcome(guildId, names) end }
    end
    if #pending > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_PENDING_ASKS_FIRST), #pending), fn = function()
            A.Confirm(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_APPLICATIONS),
                string.format(GetString(#pending == 1 and SI_FURYSGUILDTOOLSET_ACCEPT_THEY_ARE_ACCEPTED_ONE_AT_1_APPLICATION
                        or SI_FURYSGUILDTOOLSET_ACCEPT_THEY_ARE_ACCEPTED_ONE_AT_N_APPLICATIONS),
                    #pending,
                GT.Report.NameList(pending)), function()
                GT.Report:RunBulk(self.tabDef, GetString(SI_FURYSGUILDTOOLSET_ACCEPT_APPLICATIONS), pending, function(entry)
                    return self:AppAccept(entry.guildId, entry.name, true)
                end)
            end)
        end }
    end
    return items
end

function Recruit:HasWelcome(guildId)
    local welcome = self:WelcomeFor(guildId)
    return welcome and zo_strtrim(welcome.text or "") ~= ""
end

function Recruit:AppRecord(guildId, name)
    for _, r in pairs(self.sv.apps) do
        if r.g == guildId and r.n == name then return r end
    end
end

-- The picked rows in r's guild, when r is one of them; otherwise just r. Read at click time.
function Recruit:AppPicked(r)
    local tab = self.tabDef
    if not (tab and tab.selection and tab.selInfo and tab.selection:Has(r.n .. "|" .. r.g)) then
        return { r.n }
    end
    local names = {}
    for _, key in ipairs(tab.selection:List()) do
        local entry = tab.selInfo[key]
        if type(entry) == "table" and entry.guildId == r.g and WelcomeOK(self:AppRecord(entry.guildId, entry.name)) then
            names[#names + 1] = entry.name
        end
    end
    return #names > 0 and names or { r.n }
end

-- One welcome in the guild chat box naming everyone (Recruit:WelcomeInChat adds each name to
-- the waiting welcome; past the chat limit the rest get a [Say welcome] link). Never sends.
function Recruit:AppWelcome(guildId, names)
    for _, name in ipairs(names) do self:WelcomeInChat(guildId, name, true) end
end

function Recruit:AppMenu(r)
    local g, name = r.g, r.n
    local items = {}
    if r.st == "p" then
        if CanManage(g) then
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_NAME), name),
                tip = GetString(SI_FURYSGUILDTOOLSET_ACCEPTS_THE_APPLICATION_RIGHT_AWAY_ONE),
                fn = function() self:AppAccept(g, name) end }
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DECLINE_ASKS_FIRST),
                tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_DECLINE_WINDOW),
                fn = function() self:AppDecline(g, name) end }
        else
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ACCEPT_OR_DECLINE_YOUR_RANK_CAN),
                tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_THIS_GUILD_DOESN),
                fn = function() U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE), U.GuildName(g)) end }
        end
    end
    -- Take back an invite they haven't answered yet, like the game roster's "Uninvite from Guild".
    -- Needs the Remove permission, as in the game.
    if r.st == "i" and U.HasPermission(g, GUILD_PERMISSION_REMOVE) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CANCEL_INVITE_ASKS_FIRST),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_BACK_THE_INVITE_TO_GUILD), U.GuildName(g)),
            fn = function() self:AppUninvite(g, name) end }
    end
    items[#items + 1] = { label = r.src == "w" and (GetString(SI_FURYSGUILDTOOLSET_SHOW_WHAT_THEY_WHISPERED))
        or GetString(SI_FURYSGUILDTOOLSET_SHOW_THE_WHOLE_APPLICATION), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_THEY_WROTE_IN_A),
        fn = function() GT.Report:ShowCopy((r.m and r.m ~= "") and r.m or GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGE)) end }
    -- The join welcome from here too, for a missed Enter. Same as the Members tab item: only fills the
    -- chat box, never sends. Not for declined, withdrawn or expired. With several rows picked
    -- (Ctrl-click / Shift-click), one welcome names them all.
    if WelcomeOK(r) and self:HasWelcome(g) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR_IN), name, U.GuildName(g)),
            fn = function() self:AppWelcome(g, self:AppPicked(r)) end }
    end
    for _, item in ipairs(GT.Report.ContactItems(name, { guildId = g })) do items[#items + 1] = item end
    if r.st ~= "p" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_THE_LOG),
            tip = GetString(SI_FURYSGUILDTOOLSET_FORGETS_THIS_APPLICATION_NOTHING_CHANGES_IN),
            fn = function() self.sv.apps[Key(g, name)] = nil; GT.Report:RefreshIfShown() end }
    end
    return items
end

function Recruit:AppUninvite(guildId, name)
    local function StillInvited()
        local wanted = zo_strlower(name)
        for i = 1, GetNumGuildInvitees(guildId) do
            if zo_strlower(U.NormalizeName(GetGuildInviteeInfo(guildId, i))) == wanted then return true end
        end
        return false
    end
    if not StillInvited() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_HAS_NO_OPEN_INVITE_TO_THEY), name, U.GuildName(guildId))
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CANCEL_INVITE),
        string.format(GetString(SI_FURYSGUILDTOOLSET_TAKE_BACK_THE_INVITE_TO_FOR), U.GuildName(guildId), name),
        GetString(SI_FURYSGUILDTOOLSET_TAKE_BACK), function()
        if not StillInvited() then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_HAS_NO_OPEN_INVITE_TO_ANYMORE), name, U.GuildName(guildId))
            return
        end
        GuildUninvite(guildId, name)
        local r = self.sv.apps[Key(guildId, U.NormalizeName(name))]
        if r and r.st == "i" then r.st, r.done = "c", GetTimeStamp() end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_FOR_TAKEN_BACK), U.GuildName(guildId), name)
        self:AppChanged()
    end)
end

-- Show and Guild are drop-downs. Show keeps Pending first and All on top; the single statuses follow A
-- to Z.
local SHOW_MENU = {}
for i, s in ipairs(SHOW) do SHOW_MENU[i] = s end
do
    local top = { table.remove(SHOW_MENU, 1), table.remove(SHOW_MENU, 1) }
    table.sort(SHOW_MENU, function(a, b) return a.label < b.label end)
    table.insert(SHOW_MENU, 1, top[2])
    table.insert(SHOW_MENU, 1, top[1])
end

function Recruit:AppFooter()
    local sv = self.sv
    local footer = {
        self:ViewButton(),
        GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_MENU, sv.appShow,
            GetString(SI_FURYSGUILDTOOLSET_PENDING_FIRST_ALL_NEWEST_FIRST_OR), function(id) sv.appShow = id end),
    }
    if #U.GetGuildIds() > 1 then
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), GT.Report.GuildChoices(), sv.appGuild,
            GetString(SI_FURYSGUILDTOOLSET_WHICH_GUILDS_APPLICATIONS_TO_SHOW_GUILDS), function(value) sv.appGuild = value end, true)
    end
    footer[#footer + 1] = self:InviteButton(GT.Report.OneGuild(sv.appGuild))
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ACCEPT_ALL_PENDING),
        tip = GetString(SI_FURYSGUILDTOOLSET_ACCEPTS_EVERY_PENDING_APPLICATION_IN_THE),
        fn = function() self:AcceptAll() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_OPEN_GAME_PAGE),
        tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_OWN_GUILD),
        fn = function() self:OpenGamePage(GT.Report.OneGuild(sv.appGuild) or self:GuildId()) end }
    return footer
end

function Recruit:AppExportLines()
    local lines = { table.concat({ "Guild", "Account", "Character", "Level", "Applied", "Status", "By", "Closed", "Application" }, "\t") }
    for _, r in ipairs(self:AppList()) do
        lines[#lines + 1] = table.concat({ U.GuildName(r.g), r.n, r.c or "", LevelText(r), U.FormatDate(r.at or r.seen),
            StatusText(r, true), r.by or "", r.done and U.FormatDate(r.done) or "", ((r.m or ""):gsub("[\t\r\n]+", " ")) }, "\t")
    end
    return lines
end

-- Status bar: "Applications N" is its own label, so a click on it opens this view and a drag
-- anywhere else still moves the bar.
function Recruit:AppBarClick(button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    self:ShowApps()
end

function Recruit:AppBarTip()
    if self.sv.appLog then return GetString(SI_FURYSGUILDTOOLSET_PENDING_GUILD_APPLICATIONS_CLICK_TO_OPEN) end
    return GetString(SI_FURYSGUILDTOOLSET_PENDING_GUILD_APPLICATIONS_CLICK_TO_OPEN_2)
end

-- Settings: one box on the Recruiting page.
function Recruit:AppSettings(controls)
    local sv, dflt = self.sv, self.defaults
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_LOG) }
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_A_LOG_OF_GUILD_APPLICATIONS),
        requiresReload = true,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVES_EVERY_APPLICATION_TO_YOUR_GUILDS),
        getFunc = function() return sv.appLog end, setFunc = function(v) sv.appLog = v; self:ListenApps(); GT.Report:RefreshIfShown() end,
            default = dflt.appLog }
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_CLOSED_APPLICATIONS_FOR_DAYS), min = 7,
        max = 365, step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED_DECLINED_WITHDRAWN_AND_EXPIRED_APPLICAT),
        getFunc = LibFury.SvGet(sv, "appKeepDays"), setFunc = LibFury.SvSet(sv, "appKeepDays"), default = dflt.appKeepDays,
        disabled = function() return not sv.appLog end }
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_CHAT_LINE_FOR_NEW_APPLICATIONS),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_A_CHAT_LINE_WITH_A_SEE),
        getFunc = LibFury.SvGet(sv, "appChat"), setFunc = LibFury.SvSet(sv, "appChat"), default = dflt.appChat,
        disabled = function() return not sv.appLog end }
end
