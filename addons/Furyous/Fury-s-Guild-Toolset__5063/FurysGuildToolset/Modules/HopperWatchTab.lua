-- Hopper Watch: the Bad Guys tab with its rows, menus and settings. See HopperWatch.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local HopperWatch = GT:GetModule("hoppers")
local I = HopperWatch.inner
local OpenHops = I.OpenHops

-- Show, Guild and the search box narrow the Bad Guys list.
local SHOW_CHOICES = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYONE) },
    { id = "bans", label = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED) },
    { id = "hops", label = GetString(SI_FURYSGUILDTOOLSET_NEW_HOPPERS) },
    { id = "watch", label = GetString(SI_FURYSGUILDTOOLSET_WATCHED) },
}

HopperWatch.watchColumns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 180, sort = "name" },
    { title = GetString(SI_FURYSGUILDTOOLSET_LEVEL), width = 240, sort = "level",
        tip = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_ON_THE_GAME_S_BLACKLIST) },
    { title = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_BY), width = 200, sort = "by",
        tip = GetString(SI_FURYSGUILDTOOLSET_WHO_PUT_THEM_ON_THE_BLACKLIST) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 330, sort = "note",
        tip = GetString(SI_FURYSGUILDTOOLSET_WHY_THEY_ARE_HERE_EACH_GUILD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 110, sort = "added",
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_NEWEST_OF_WHEN_THEY_WERE) },
}

-- Edit blacklist note and Remove from blacklist, like the game's Blacklist screen, for each guild
-- blacklist they are on where your rank has Manage Blacklist. The entry is looked up by name at the
-- click: the list can change while the menu is open.
local function BlacklistIndex(guildId, name)
    local wanted = zo_strlower(name)
    for i = 1, GetNumGuildBlacklistEntries(guildId) do
        local accountName = GetGuildBlacklistInfoAt(guildId, i)
        if zo_strlower(accountName or "") == wanted then return i end
    end
    return nil
end

local function BlacklistResult(guildId, name, result, what)
    if ZO_GuildRecruitment_Manager.IsBlacklistResultSuccessful(result) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IN_5), name, what, U.GuildName(guildId))
    else
        U.Print("%s: %s", U.GuildName(guildId), GetString("SI_GUILDBLACKLISTRESPONSE", result))
    end
    zo_callLater(function() GT.Report:RefreshIfShown() end, 500)
end

function HopperWatch:BlacklistEditItems(name, bans)
    local items = {}
    local several = #bans > 1
    for _, ban in ipairs(bans) do
        local guildId = ban.guildId
        if U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST) then
            items[#items + 1] = { label = several
                and string.format(GetString(SI_FURYSGUILDTOOLSET_EDIT_BLACKLIST_NOTE_GUILD), U.GuildName(guildId))
                or GetString(SI_FURYSGUILDTOOLSET_EDIT_BLACKLIST_NOTE),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_EDIT_NOTE_BOX_FOR), name, U.GuildName(guildId)),
                fn = function()
                    local index = BlacklistIndex(guildId, name)
                    if not index then
                        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST), name, U.GuildName(guildId))
                        return
                    end
                    local _, current = GetGuildBlacklistInfoAt(guildId, index)
                    ZO_Dialogs_ShowDialog("EDIT_NOTE", { displayName = name, note = current or "", changedCallback = function(_, newNote)
                        local i = BlacklistIndex(guildId, name)   -- again: the list can change while the box is open
                        if not i then
                            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST_2), name, U.GuildName(guildId))
                            return
                        end
                        BlacklistResult(guildId, name, SetGuildBlacklistNote(guildId, i, newNote),
                            GetString(SI_FURYSGUILDTOOLSET_HAS_A_NEW_BLACKLIST_NOTE))
                    end })
                end }
            items[#items + 1] = { label = several
                and string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_GUILD_ASKS_FIRST), U.GuildName(guildId))
                or GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_NAME_OFF_THE_GUILD_BLACKLIST), name, U.GuildName(guildId)),
                fn = function()
                    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_2),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_TAKE_OFF_THE_BLACKLIST_NOTE), name, U.GuildName(guildId),
                        ban.note ~= "" and ban.note or GetString(SI_FURYSGUILDTOOLSET_NONE)), GetString(SI_DIALOG_REMOVE), function()
                        local index = BlacklistIndex(guildId, name)
                        if not index then
                            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST), name, U.GuildName(guildId))
                            return
                        end
                        BlacklistResult(guildId, name, RemoveFromGuildBlacklist(guildId, index),
                            GetString(SI_FURYSGUILDTOOLSET_IS_OFF_THE_BLACKLIST))
                    end)
                end }
        end
    end
    return items
end

function HopperWatch:WatchlistTabRows()
    local rows = {}
    for _, e in ipairs(self:GetShownEntries()) do
        local name = e.name
        local open = OpenHops(e)
        local actions = {}
        for _, record in ipairs(open) do
            actions[#actions + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_DISMISS_HOPPER_GUILD), record.guildName),
                tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_THIS_HOP_OFF_THE_LIST), fn = function()
                record.status = "dismissed"
                GT.Report:RefreshIfShown()
            end }
        end
        if e.watch then
            actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING),
                tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_THEM_OFF_YOUR_WATCHLIST_THEY), fn = function() self:RemoveWatch(name) end }
        else
            -- Anyone here can be watched, blacklisted ones too.
            actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_TO_WATCHLIST),
                tip = GetString(SI_FURYSGUILDTOOLSET_ADDS_THEM_TO_YOUR_OWN_WATCHLIST), fn = function()
                self:AddWatch(name, self:NoteText(e, true))
            end }
        end
        -- Kick and blacklist starts with the hopper note, or the watch reason; the watch entry goes
        -- once the blacklist worked (Actions.Blacklist).
        local note = open[1] and self:BlacklistNote(open[1]) or e.watch and e.watch.reason or nil
        for _, item in ipairs(GT.Report.ContactItems(name, { note = note })) do actions[#actions + 1] = item end
        for _, item in ipairs(self:BlacklistEditItems(name, e.bans)) do actions[#actions + 1] = item end
        -- Worked out when the mouse comes over the row
        local function Tip()
        local tip = {}
        for _, ban in ipairs(e.bans) do
            local by = ban.who and string.format(GetString(SI_FURYSGUILDTOOLSET_BY_ON), ban.who, U.ShownDate(ban.ts))
                or GetString(SI_FURYSGUILDTOOLSET_BY_WHOM_IS_UNKNOWN)
            tip[#tip + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_IN_2), U.GuildName(ban.guildId), by, ban.note ~= ""
                and ban.note or GetString(SI_FURYSGUILDTOOLSET_NO_NOTE))
        end
        for _, record in ipairs(e.hops) do
            tip[#tip + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_3), record.status == "open"
                and (GetString(SI_FURYSGUILDTOOLSET_NEW_HOPPER_IN)) or GetString(SI_FURYSGUILDTOOLSET_HOPPED), record.guildName,
                U.ShownDate(record.joinTs), record.kicked and "kicked" or "left", U.ShownDate(record.leaveTs))
        end
        if e.watch then
            tip[#tip + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ON_YOUR_WATCHLIST_SINCE_DATE), U.ShownDate(e.watch.ts),
                e.watch.reason or "")
        end
        return table.concat(tip, "\n")
        end
        local ts = self:LatestTs(e)
        rows[#rows + 1] = GT.Report.AddMenu({
            cells = { name, self:LevelText(e), self:ByText(e), self:NoteText(e), ts > 0 and U.FormatAgo(ts) or "" },
            tooltip = Tip,
            key = name, sel = { name = name, watched = e.watch ~= nil, note = (e.watch and e.watch.reason) or self:NoteText(e, true) },
        }, actions)
    end
    return rows
end

-- What the "N selected" button offers on the Bad Guys tab. list = { { name =,
-- watched =, note = }, ... }. Each asks first; blacklisting goes one person at a time.
function HopperWatch:BulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    local add, stop = {}, {}
    for _, entry in ipairs(list) do
        if entry.watched then stop[#stop + 1] = entry else add[#add + 1] = entry end
    end
    if #add > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_WATCHLIST_ASKS_FIRST), #add), fn = function()
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_WATCHLIST),
                string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_PEOPLE_TO_YOUR_WATCHLIST_EACH_WITH),
                string.format(GetString(#add == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), #add),
                        GT.Report.NameList(add)),
                    GetString(SI_FURYSGUILDTOOLSET_ADD), function()
                for _, entry in ipairs(add) do self:AddWatch(entry.name, entry.note) end
                GT.Report:ClearSelection(GT.Report:GetTab("watchlist"))
            end)
        end }
    end
    if #stop > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING_ASKS_FIRST), #stop), fn = function()
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING),
                string.format(GetString(SI_FURYSGUILDTOOLSET_TAKE_PEOPLE_OFF_YOUR_WATCHLIST),
                string.format(GetString(#stop == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), #stop),
                        GT.Report.NameList(stop)),
                    GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING), function()
                for _, entry in ipairs(stop) do self:RemoveWatch(entry.name) end
                GT.Report:ClearSelection(GT.Report:GetTab("watchlist"))
            end, nil, "danger")
        end }
    end
    local function NotYetIn(gid)
        local targets = {}
        for _, entry in ipairs(list) do
            if not self:IsOnGuildBlacklist(gid, entry.name) and entry.name ~= GetDisplayName() then
                targets[#targets + 1] = entry
            end
        end
        return targets
    end
    local first = true
    for _, guildId in ipairs(U.GetGuildIds()) do
        if U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST) then
            local gid = guildId
            local targets = NotYetIn(gid)
            if #targets > 0 then
                items[#items + 1] = { divider = first,
                    label = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_ASKS_FIRST), #targets, U.GuildName(gid)),
                    fn = function()
                    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_GUILD), U.GuildName(gid)),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_PEOPLE_TO_THE_BLACKLIST_OF_EACH),
                            string.format(GetString(#targets == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE
                                        or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY),
                                    #targets),
                                U.GuildName(gid), GT.Report.NameList(targets),
                            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_N), #targets), function()
                            GT.Report:RunBulk(GT.Report:GetTab("watchlist"),
                                string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_GUILD), U.GuildName(gid)),
                                    targets, function(entry)
                                return GT.Actions.Blacklist(gid, entry.name, entry.note or "", true)
                            end)
                        end, nil, "danger")
                end }
                first = false
            end
        end
    end
    return items
end

function HopperWatch:WatchlistTabSummary()
    local watched, banned, hoppers = 0, 0, 0
    for _, e in ipairs(self:GetWatchEntries()) do
        if e.watch then watched = watched + 1 end
        if #e.bans > 0 then banned = banned + 1 end
        if #OpenHops(e) > 0 then hoppers = hoppers + 1 end
    end
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_IN_YOUR_GUILDS_NEW_HOPPERS), banned, hoppers, watched)
    local shown = #self:GetShownEntries()
    if shown < #self:GetWatchEntries() then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_SHOWING_N_TEXT), shown, text)
    end
    if not self.sv.enabled then
        return text .. GetString(SI_FURYSGUILDTOOLSET_HOPPERS_SHOW_ONCE_THE_HOPPER_REPORT)
    end
    local limits = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            limits[#limits + 1] = string.format("%s %dh", U.GuildName(guildId), self:G(guildId).maxHours)
        end
    end
    if #limits > 0 then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_HOPPER_LIMIT), text, table.concat(limits, ", "))
    end
    return text
end

function HopperWatch:RegisterTabs()
    -- A named local function, not a multi-line table field.
    local function WatchSort(key)
        local sort = self.watchSort or { key = "added", desc = true }
        if sort.key == key then sort.desc = not sort.desc else sort = { key = key, desc = key == "added" } end
        self.watchSort = sort
        GT.Report:RefreshIfShown()
    end
    GT.Report:RegisterTab({
        id = "watchlist",
        -- Blacklist (was Watchlist). Bad Guys, with the Bank hoppers tab in it.
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_TO_KEEP_OUT_OR_KEEP),
        title = function()
            local new = self.sv.enabled and self:CountOpen() or 0
            if new > 0 then
                return string.format(GetString(SI_FURYSGUILDTOOLSET_BAD_GUYS_NEW), #self:GetWatchEntries(), new)
            end
            return string.format(GetString(SI_FURYSGUILDTOOLSET_BAD_GUYS), #self:GetWatchEntries())
        end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_ONE_LIST_WITH_A_LEVEL_FOR),
            GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_BY_THE_OFFICER_WHO_PUT),
            GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_SOMEONE_TO_DISMISS_A),
            GetString(SI_FURYSGUILDTOOLSET_HOPPERS_NEED_BANK_HOPPERS_TURNED_ON),
        },
        emptyText = function()
            if #self:GetWatchEntries() > 0 then
                return GetString(SI_FURYSGUILDTOOLSET_NOBODY_HERE_MATCHES_SHOW_GUILD_AND)
            end
            return GetString(SI_FURYSGUILDTOOLSET_NO_BAD_GUYS_NOBODY_IS_BLACKLISTED)
        end,
        searchable = true,
        searchText = self:Filter().search,
        OnSearchChanged = function(text) self:Filter().search = text end,
        columns = HopperWatch.watchColumns,
        sortKey = function()
            local sort = self.watchSort or { key = "added", desc = true }
            return sort.key, sort.desc
        end,
        OnSort = WatchSort,
        GetSummary = function() return self:WatchlistTabSummary() end,
        GetExportLines = function() return self:WatchlistTabExportLines() end,
        GetRows = function() return self:WatchlistTabRows() end,
        selectable = true,   -- Ctrl-click / Shift-click picks several people
        GetBulkItems = function(list) return self:BulkItems(list) end,
        footer = function() return {
            GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_CHOICES, self:Filter().show,
                GetString(SI_FURYSGUILDTOOLSET_SHOW_EVERYONE_OR_ONLY_THE_BLACKLISTED), function(id) self:Filter().show = id end),
            GT.Report.GuildChoiceButton(self:Filter().guildId,
                GetString(SI_FURYSGUILDTOOLSET_SHOW_EVERYONE_OR_ONLY_PEOPLE_BLACKLISTED),
                function(value) self:Filter().guildId = value end, true),
            { label = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_ALL_NEW_HOPPERS),
                tip = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTS_EVERY_NEW_HOPPER_ON_THIS), fn = function()
                local targets = {}
                for _, record in ipairs(self.sv.records) do
                    if record.status == "open" and U.IsPlayerInGuild(record.guildId) and GT:IsAlertGuild(record.guildId) then
                        targets[#targets + 1] = record
                    end
                end
                if #targets == 0 then
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_NEW_HOPPERS_TO_BLACKLIST))
                    return
                end
                A.Confirm(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_HOPPERS),
                    zo_strformat(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_YOUR_GUILD_BLACKLISTS), #targets)
                    .. GetString(SI_FURYSGUILDTOOLSET_IN_GUILDS_WHERE_MAIL_MEMBERS_YOU), function()
                    for _, record in ipairs(targets) do self:BlacklistRecord(record) end
                end)
            end },
        } end,
    })
end

-- Settings

function HopperWatch:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ENABLE_HOPPER_REPORT), getFunc = function() return sv.enabled end,
          setFunc = function(v) sv.enabled = v; self:UpdateEventRegistration() end, default = defaults.enabled, requiresReload = true },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_HOW_SOON_A_LEAVE_COUNTS_KICKS) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_4)),
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_AT_LOGIN_WHEN_2),
          getFunc = LibFury.SvGet(sv, "openWindowOnLogin"), setFunc = LibFury.SvSet(sv, "openWindowOnLogin"),
          default = defaults.openWindowOnLogin },
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST),
        state = function() return sv.enabled end, controls = controls }
end

-- One guild's hopper settings, inside that guild's Rules submenu.
function HopperWatch:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local list = {
        { type = "header", name = "Bank hoppers and watchlist" },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_FLAG_IF_THEY_LEAVE_WITHIN_HOURS), min = 1, max = 336, step = 1,
          getFunc = LibFury.SvGet(g, "maxHours"), setFunc = LibFury.SvSet(g, "maxHours"), default = defaults.maxHours },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_ALSO_LIST_PEOPLE_WHO_WERE_KICKED),
            getFunc = LibFury.SvGet(g, "countKicks"),
          setFunc = LibFury.SvSet(g, "countKicks"), default = defaults.countKicks },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_ADD_HOPPERS_TO_THE_WATCHLIST_AUTOMATICALLY),
            getFunc = LibFury.SvGet(g, "autoWatchlist"),
          setFunc = LibFury.SvSet(g, "autoWatchlist"), default = defaults.autoWatchlist },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_NOTE),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_IS_HOW_LONG_THEY_STAYED),
          getFunc = LibFury.SvGet(g, "blacklistNote"), setFunc = LibFury.SvSet(g, "blacklistNote"), default = defaults.blacklistNote },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_ALERT_WHEN_A_WATCHED_OR_BLACKLISTED),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ANYONE_ON_YOUR_WATCHLIST_OR_ANYONE),
                getFunc = LibFury.SvGet(g, "alertOnWatchlistJoin"),
          setFunc = LibFury.SvSet(g, "alertOnWatchlistJoin"), default = defaults.alertOnWatchlistJoin },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
end
