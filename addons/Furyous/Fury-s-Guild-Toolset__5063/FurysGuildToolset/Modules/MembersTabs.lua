-- Members and Inactive tabs: the tabs themselves, with their rows, top lines and exports. See Members.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Members = GT:GetModule("members")
local I = Members.inner
local DAY, FormatDay, OneLine, DismissKey = I.DAY, I.FormatDay, I.OneLine, I.DismissKey

-- Show replaces the Online only button. Saved as filter.show; before that,
-- hideOffline = true meant Online.
-- "Removed" lists people who left or were kicked, with their old rank (Modules/RemovedMembers.lua).
local SHOW_CHOICES = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYONE) },
    { id = "offline", label = GetString(SI_PLAYERSTATUS4) }, { id = "online", label = GetString(SI_PLAYERSTATUS1) },
    { id = "removed", label = GetString(SI_FURYSGUILDTOOLSET_REMOVED) } }

-- Short "In guild" cell for the Inactive tab: "120.4d", or "before 2026-10-19" in grey.
function Members:InGuildCell(m)
    local rec = self:GetRankInfo(m.guildId, m.name)
    if rec and rec.joined then return U.FormatDuration(GetTimeStamp() - rec.joined) end
    local oldest = self.sv.oldest[m.guildId]
    return "|c" .. GT.Theme.HEX.SUB
        .. (oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_BEFORE_DAY), FormatDay(oldest))
            or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
        .. "|r"
end

function Members:GetInactiveRow(m)
    local cells = {
        m.name,
        "|c" .. self:GetRankColor(m.rankIndex) .. m.rankName .. "|r",
        "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r",
        "|c" .. GT.Theme.HEX.ORANGE .. U.FormatDuration(m.offlineSecs) .. "|r",
        FormatDay(m.lastOnline),
        m.limitDays .. "d",
        self:InGuildCell(m),
        "|c" .. GT.Theme.HEX.SUB .. OneLine(m.note) .. "|r",
    }
    -- Worked out when the mouse comes over the row
    local function tooltip()
        return table.concat({
            m.name .. " - " .. U.GuildName(m.guildId),
            string.format(GetString(SI_FURYSGUILDTOOLSET_IN_GUILD_TEXT), self:DescribeJoined(m)),
            string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_HELD_TIME), m.rankName, self:DescribeRankTime(m)),
            string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE_TEXT), FormatDay(m.lastOnline)),
            string.format(GetString(SI_FURYSGUILDTOOLSET_NOTE_TEXT), m.note ~= "" and m.note or GetString(SI_FURYSGUILDTOOLSET_NONE_3)),
        }, "\n")
    end
    return GT.Report.AddLazyMenu({ cells = cells, tooltip = tooltip }, function() return self:MemberItems(m, true) end, true)
end

-- Tabs

function Members:MembersTabRows(tab)
    if self:ShowFilter() == "removed" then
        return self:RemovedRows(tab.searchText, false, not self:GetGuildFilter())
    end
    local rows = {}
    for _, m in ipairs(self:GetVisibleMembers(tab.searchText)) do rows[#rows + 1] = self:GetMemberRow(m) end
    for _, row in ipairs(self:InviteeRows(tab.searchText)) do rows[#rows + 1] = row end
    return rows
end

-- Invites they haven't answered yet, greyed at the bottom like the game roster's "Pending Invite"
-- rows. Hidden with Show: Online, and when a rank filter leaves out the rank they were invited at. Not
-- counted as members anywhere.
function Members:GetInvitees(searchText)
    local list = {}
    if self:ShowFilter() == "online" or self:ShowFilter() == "removed" then return list end
    local search = zo_strlower(searchText or "")
    for _, guildId in ipairs(U.GetGuildIds()) do
        local invitees = 0
        if self:GuildShown(guildId) then invitees = GetNumGuildInvitees(guildId) end
        for i = 1, invitees do
            local name, rankIndex = GetGuildInviteeInfo(guildId, i)
            local m = { guildId = guildId, name = name, rankIndex = rankIndex, rankName = GetFinalGuildRankName(guildId, rankIndex) }
            if self:RankMatches(self.sv.filter, m) and (search == "" or zo_strlower(name):find(search, 1, true)
                or (GetString(SI_FURYSGUILDTOOLSET_PENDING_INVITE)):find(search, 1, true)) then
                list[#list + 1] = m
            end
        end
    end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    return list
end

function Members:InviteeRows(searchText)
    local rows = {}
    local all = not self:GetGuildFilter()
    for _, m in ipairs(self:GetInvitees(searchText)) do
        local cells = { "", "", "|c" .. GT.Theme.HEX.MUTED .. m.name .. "|r", GetString(SI_FURYSGUILDTOOLSET_PENDING_INVITE_2), "", "", "",
            "", "", "" }
        if all then cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r" end
        cells[#cells + 1] = ""
        local row = { cells = cells, faded = true,
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITED_HASN_T_ANSWERED_YET_JOINS), m.name, U.GuildName(m.guildId),
                m.rankName) }
        local items = {}
        if U.HasPermission(m.guildId, GUILD_PERMISSION_REMOVE) then
            items[1] = { label = GetString(SI_FURYSGUILDTOOLSET_CANCEL_INVITE_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_BACK_THE_INVITE_TO_GUILD), U.GuildName(m.guildId)),
                fn = function() GT.Recruit:AppUninvite(m.guildId, m.name) end }
        end
        for _, item in ipairs(GT.Report.ContactItems(m.name, { guildId = m.guildId, noRemove = true })) do items[#items + 1] = item end
        rows[#rows + 1] = GT.Report.AddMenu(row, items)
    end
    return rows
end

function Members:MembersTabExportLines(tab)
    if self:ShowFilter() == "removed" then return self:RemovedExportLines(tab.searchText) end
    local lines = { "Guild\tMember\tRank\tStatus\tCharacter\tAlliance\tClass\tLevel\tChampion Points\tLocation\tIn guild " ..
        "since\tDays in guild\tAt rank since\tDays at rank\tLast promoted\tLast online\tDays offline\tNote" }
    local now = GetTimeStamp()
    for _, m in ipairs(self:GetVisibleMembers(tab.searchText)) do
        local rec = self:GetRankInfo(m.guildId, m.name)
        local oldest = self.sv.oldest[m.guildId]
        local since = (rec and rec.changed) and FormatDay(rec.changed) or (oldest and ("before " .. FormatDay(oldest)) or "")
        -- check-ok decimal-marks: the export writes numbers the English way
        local daysAt = (rec and rec.changed) and string.format("%.1f", (now - rec.changed) / DAY) or ""
        local joined = (rec and rec.joined) and FormatDay(rec.joined) or (oldest and ("before " .. FormatDay(oldest)) or "")
        -- check-ok decimal-marks: the export writes numbers the English way
        local daysIn = (rec and rec.joined) and string.format("%.1f", (now - rec.joined) / DAY) or ""
        local promoted = (rec and rec.promoted) and FormatDay(rec.promoted) or ""
        lines[#lines + 1] = table.concat({ U.GuildName(m.guildId), m.name, m.rankName, self:StatusName(m), m.character,
            self:AllianceName(m), self:ClassName(m), m.level or 0, m.championPoints or 0, m.zone, joined, daysIn, since, daysAt, promoted,
            -- check-ok decimal-marks: the export writes numbers the English way
            m.online and "online" or FormatDay(m.lastOnline), string.format("%.1f", m.offlineSecs / DAY), OneLine(m.note) }, "\t")
    end
    return lines
end

function Members:InactiveTabRows()
    local rows = {}
    for _, m in ipairs(self:GetVisibleInactive()) do rows[#rows + 1] = self:GetInactiveRow(m) end
    return rows
end

function Members:InactiveTabExportLines()
    local lines = { "Guild\tMember\tRank\tLast online\tDays offline\tLimit (days)\tIn guild since\tDays in guild\tNote" }
    local now = GetTimeStamp()
    for _, m in ipairs(self:GetVisibleInactive()) do
        local rec = self:GetRankInfo(m.guildId, m.name)
        local oldest = self.sv.oldest[m.guildId]
        local joined = (rec and rec.joined) and FormatDay(rec.joined) or (oldest and ("before " .. FormatDay(oldest)) or "")
        -- check-ok decimal-marks: the export writes numbers the English way
        local daysIn = (rec and rec.joined) and string.format("%.1f", (now - rec.joined) / DAY) or ""
        lines[#lines + 1] = table.concat({ U.GuildName(m.guildId), m.name, m.rankName, FormatDay(m.lastOnline),
            -- check-ok decimal-marks: the export writes numbers the English way
            string.format("%.1f", m.offlineSecs / DAY), m.limitDays, joined, daysIn, OneLine(m.note) }, "\t")
    end
    return lines
end

function Members:MembersTabSummary(membersTab)
    if self:ShowFilter() == "removed" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVED_SUMMARY), GT.Report.GuildsText(self.sv.filter.guildId),
            #self:GetRemovedList(membersTab.searchText))
    end
    local invites = #self:GetInvitees(membersTab.searchText)
    local pending = invites > 0
        and string.format(GetString(invites == 1 and SI_FURYSGUILDTOOLSET_N1_PENDING_INVITE_AT_THE_BOTTOM
                or SI_FURYSGUILDTOOLSET_N_PENDING_INVITES_AT_THE_BOTTOM),
            invites)
        or ""
    return string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_CLICK_A_COLUMN_HEADER_TO),
        GT.Report.GuildsText(self.sv.filter.guildId), #self:GetVisibleMembers(membersTab.searchText), pending)
end

function Members:InactiveTabSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            local g = self:G(guildId)
            if g.inactiveEnabled then
                parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OFFICERS_D_MEMBERS_D_RECRUITS_D), U.GuildName(guildId),
                    g.officerDays, g.memberDays, g.recruitDays)
            else
                parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_OFF), U.GuildName(guildId))
            end
        end
    end
    if #parts == 0 then return "" end   -- no guild ticked: the tab says so itself
    return string.format(GetString(SI_FURYSGUILDTOOLSET_LIMITS), self:GetSlotSummary(), table.concat(parts, "; "))
end

function Members:RegisterTabs()
    local membersTab
    membersTab = {
        id = "members",
        title = function() return self:GetMembersTitle(membersTab.searchText) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_IN_YOUR_GUILDS_STATUS_ALLIANCE),
        searchable = true,
        selectable = true,   -- Ctrl-click / Shift-click picks several members
        GetBulkItems = function(list) return self:BulkItems(list) end,
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_MEMBERS_MATCH_CLEAR_THE_SEARCH),
        columns = function() return self:GetColumns() end,
        sortKey = function() return self.sv.filter.sort, self.sv.filter.desc end,
        OnSort = function(key) self:OnSortClicked(self.sv.filter, key) end,
        GetSummary = function() return self:MembersTabSummary(membersTab) end,
        GetRows = function() return self:MembersTabRows(membersTab) end,
        GetExportLines = function() return self:MembersTabExportLines(membersTab) end,
        footer = function()
            local guildId = self:GetGuildFilter()
            local footer = {
                GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_CHOICES, self:ShowFilter(),
                    GetString(SI_FURYSGUILDTOOLSET_EVERYONE_OR_ONLY_MEMBERS_WHO_ARE),
                    function(id) self.sv.filter.show = id end),
            }
            for _, b in ipairs(self:GetRankFooter(self.sv.filter, guildId)) do footer[#footer + 1] = b end
            footer[#footer + 1] = GT.Report.GuildChoiceButton(self.sv.filter.guildId,
                GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_GUILDS_TO_SHOW),
                function(value) self.sv.filter.guildId = value end, true)
            -- The game's own guild invite box, same as the Recruit tab's Invite button, for the guild
            -- shown (Recruit's guild when several are shown).
            local invite = GT.Recruit:InviteButton(guildId)
            invite.label = GetString(SI_FURYSGUILDTOOLSET_ADD_MEMBER)
            footer[#footer + 1] = invite
            -- Waiting anniversary congratulations (Modules/Milestones.lua).
            local congrats = GT.Milestones:FooterButton()
            if congrats then table.insert(footer, 1, congrats) end
            return footer
        end,
    }
    GT.Report:RegisterTab(membersTab)

    local function InactiveOffText()
        return GT:FeatureOffText(self:AnyInactiveOn(), GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_ALERTS_ON_THE_GUILD_RULES), true)
    end
    GT.Report:RegisterTab({
        id = "inactive",
        searchable = "rows",   -- search box on every list tab
        GetOffText = InactiveOffText,
        tip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_HAVE_BEEN_OFFLINE_LONGER),
        title = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_INACTIVE), #self:GetInactive()) end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_HAVE_BEEN_OFFLINE),
            GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_MEMBER_TO_MAIL),
            GetString(SI_FURYSGUILDTOOLSET_LIMITS_30_DAYS_FOR_OFFICERS_21),
        },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_ONE_IS_OVER_THEIR_LIMIT),
        columns = function() return self:GetInactiveColumns() end,
        sortKey = function() return self.sv.inactiveFilter.sort, self.sv.inactiveFilter.desc end,
        OnSort = function(key) self:OnSortClicked(self.sv.inactiveFilter, key) end,
        GetSummary = function() return self:InactiveTabSummary() end,
        GetRows = function() return self:InactiveTabRows() end,
        GetExportLines = function() return self:InactiveTabExportLines() end,
        footer = function()
            local footer = self:GetRankFooter(self.sv.inactiveFilter, nil)
            footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_SHOWN),
                tip = GetString(SI_FURYSGUILDTOOLSET_HIDES_EVERYONE_LISTED_UNTIL_THEY_LOG), fn = function()
                local list = self:GetVisibleInactive()
                if #list == 0 then return end
                A.Confirm(GetString(SI_FURYSGUILDTOOLSET_DISMISS_INACTIVE),
                    zo_strformat(GetString(SI_FURYSGUILDTOOLSET_HIDE_THE_SHOWN_UNTIL_THEY_LOG), #list), function()
                    for _, m in ipairs(list) do self.sv.dismissed[DismissKey(m.guildId, m.name)] = m.lastOnline end
                    GT.Report:RefreshIfShown()
                end)
            end }
            footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SHOW_DISMISSED_AGAIN),
                tip = GetString(SI_FURYSGUILDTOOLSET_BRINGS_BACK_EVERYONE_YOU_DISMISSED), fn = function()
                self.sv.dismissed = {}
                GT.Report:RefreshIfShown()
            end }
            return footer
        end,
    })
end
