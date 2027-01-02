-- Recruiting, the Recruit tab: its lines, menus, buttons and export.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT.Recruit
local GUILD_MAX_MEMBERS, Short, HOW_TIP = Recruit.GUILD_MAX_MEMBERS, Recruit.Short, Recruit.HOW_TIP

-- What the number on the tab adds up: pending applications in every guild, whisper leads, welcome mails.
function Recruit:Waiting()
    local apps = 0
    for i = 1, GetNumGuilds() do apps = apps + GetGuildFinderNumGuildApplications(GetGuildId(i)) end
    return apps, U.Count(self.sv.leadList), U.Count(self.sv.mailWaiting)
end

function Recruit:TabTip()
    local tip = GetString(SI_FURYSGUILDTOOLSET_RECRUITING_ZONE_AD_COOLDOWNS_THE_ZONE)
    local apps, leads, mails = self:Waiting()
    local n = apps + leads + mails
    if n == 0 then return tip end
    return tip .. "\n" .. string.format(GetString(SI_FURYSGUILDTOOLSET_RECRUIT_NUMBER_TIP), n, apps, leads, mails)
end

function Recruit:TabTitle()
    local apps, leads, mails = self:Waiting()
    local n = apps + leads + mails
    return n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_RECRUIT_2), n) or GetString(SI_FURYSGUILDTOOLSET_RECRUIT)
end

function Recruit:TabOffText()
    if self:AnyOn() then return nil end
    return GetString(SI_FURYSGUILDTOOLSET_RECRUITING_IS_TURNED_OFF_CLICK_SET)
end

function Recruit:TabSummary()
    if self.view == "apps" and self.sv.appLog then return self:AppSummary() end
    if self.view == "removed" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVED_SUMMARY), GT.Report.GuildsText(0),
            #GT:GetModule("members"):GetRemovedList("", true))
    end
    if self.view == "score" and self.sv.score then return self:ScoreSummary() end
    local guildId = self:GuildId()
    if not guildId or guildId == 0 then return GetString(SI_FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD) end
    local open, numMembers = self:OpenSlots(guildId)
    local parts = { string.format(GetString(SI_FURYSGUILDTOOLSET_RECRUITING_FOR_MEMBERS_OPEN), U.GuildName(guildId), numMembers,
        GUILD_MAX_MEMBERS, open) }
    local pending = GetGuildFinderNumGuildApplications(guildId)
    parts[#parts + 1] = string.format(GetString(pending == 1 and SI_FURYSGUILDTOOLSET_N_PENDING_APPLICATION
            or SI_FURYSGUILDTOOLSET_N_PENDING_APPLICATIONS),
        pending)
    if not self:HasTrader(guildId) then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_TRADER_THIS_WEEK)
    end
    local line = table.concat(parts, ", ") .. "."
    if self.sv.enabled then
        local ready, total = 0, 0
        for _, zone in ipairs(self:Zones()) do
            local used = not self.sv.skipZones[zone.id]
            if used then total = total + 1 end
            if used and self:CooldownLeft(zone.id) == 0 then ready = ready + 1 end
        end
        line = line
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_ZONES_READY_OF), ready, total, self.touring
                and (GetString(SI_FURYSGUILDTOOLSET_TOUR_ON_2)) or "")
    end
    return line
end

-- The columns, the same look as the Members tab (click a heading to sort).
local function FillRow(columns)
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    return math.max(120, 1140 - used)
end

function Recruit:TabColumns()
    if self.view == "apps" and self.sv.appLog then return self:AppColumns() end
    if self.view == "removed" then return GT:GetModule("members"):RemovedColumns(#U.GetGuildIds() > 1) end
    if self.view == "score" and self.sv.score then
        local columns = {
            { title = GetString(SI_FURYSGUILDTOOLSET_KIND), width = 130,
                tip = GetString(SI_FURYSGUILDTOOLSET_A_SAVED_AD_AN_OLDER_WORDING) },
            { title = GetString(SI_FURYSGUILDTOOLSET_AD_OR_ZONE), width = 270 },
            { title = GetString(SI_FURYSGUILDTOOLSET_POSTS), width = 64,
                tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TIMES_YOU_POSTED_IT) },
            { title = GetString(SI_FURYSGUILDTOOLSET_JOINS_2), width = 64,
                tip = GetString(SI_FURYSGUILDTOOLSET_NEW_MEMBERS_IT_BROUGHT_IN_OVER) },
            { title = GetString(SI_FURYSGUILDTOOLSET_HOW_CREDITED), width = 190, tip = HOW_TIP },
            { title = GetString(SI_FURYSGUILDTOOLSET_POSTS_PER_JOIN), width = 120,
                tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_POSTS_IT_TOOK_FOR) },
            { title = GetString(SI_FURYSGUILDTOOLSET_LAST_POSTED), width = 120 },
        }
        columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_STATE), width = FillRow(columns) }
        return columns
    end
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_TYPE_2), width = 140,
            tip = GetString(SI_FURYSGUILDTOOLSET_A_WHISPER_LEAD_A_WELCOME_MAIL) },
        { title = GetString(SI_FURYSGUILDTOOLSET_NAME), width = 230, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_OR_WHICH_ZONE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_STATE), width = 120,
            tip = GetString(SI_FURYSGUILDTOOLSET_READY_ON_COOLDOWN_SKIPPED_A_LEAD) },
        { title = GetString(SI_FURYSGUILDTOOLSET_READY_IN), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_UNTIL_THE_ZONE_IS) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_AGO_THE_WHISPER_THE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_JOINS_2), width = 60, tip = GetString(SI_FURYSGUILDTOOLSET_NEW_MEMBERS_FROM_YOUR_ADS_IN) },
    }
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_DETAILS), width = FillRow(columns) }
    return columns
end

function Recruit:TabRows()
    if self.view == "apps" and self.sv.appLog then return self:AppRows() end
    -- Same list as the
    -- Members tab's Show: Removed, for all your guilds (Modules/RemovedMembers.lua).
    if self.view == "removed" then
        return GT:GetModule("members"):RemovedRows("", true, #U.GetGuildIds() > 1)
    end
    if self.view == "score" and self.sv.score then return self:ScoreRows() end
    local rows = {}
    local guildId = self:GuildId()
    local leads = {}
    for name, lead in pairs(self.sv.leadList) do leads[#leads + 1] = { name = name, lead = lead } end
    table.sort(leads, function(a, b) return a.lead.at > b.lead.at end)
    for _, entry in ipairs(leads) do
        local name = entry.name
        -- One row of columns.
        local row = { cells = { GetString(SI_FURYSGUILDTOOLSET_LEAD), name, GetString(SI_FURYSGUILDTOOLSET_WAITING), "-",
            U.FormatAgo(entry.lead.at), "-", string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPERED_TEXT), Short(entry.lead.text, 80)) },
            sortKeys = { [5] = -entry.lead.at },
            tooltip = GetString(SI_FURYSGUILDTOOLSET_SOMEONE_WHISPERED_ONE_OF_YOUR_KEYWORDS) .. entry.lead.text }
        local items = {
            { label = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GUILD), U.GuildName(guildId)),
                fn = function() self:Invite(guildId, name) end },
        }
        for _, item in ipairs(GT.Report.ContactItems(name)) do items[#items + 1] = item end
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS),
            fn = function() self.sv.leadList[name] = nil; GT.Report:RefreshIfShown() end }
        rows[#rows + 1] = GT.Report.AddMenu(row, items)
    end
    for key, job in pairs(self.sv.mailWaiting) do
        local row = { cells = { GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL), job.name, GetString(SI_FURYSGUILDTOOLSET_TO_WRITE), "-",
            U.FormatAgo(job.at), "-", string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_GUILD), U.GuildName(job.guildId)) },
            sortKeys = { [5] = -job.at },
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THEY_JOINED_WHILE_OFFLINE_WRITE_THEM) }
        rows[#rows + 1] = GT.Report.AddMenu(row, {
            { label = GetString(SI_FURYSGUILDTOOLSET_WRITE_WELCOME_MAIL), fn = function() self:OpenWelcomeMail(job.guildId, job.name) end },
            { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS),
                fn = function() self.sv.mailWaiting[key] = nil; GT.Report:RefreshIfShown() end },
        })
    end
    if self.sv.enabled then
        local here = self:CurrentZoneId()
        for _, zone in ipairs(self:Zones()) do
            local zoneId = zone.id
            local status
            local left = self:CooldownLeft(zoneId)
            if self.sv.skipZones[zoneId] then
                status = GetString(SI_FURYSGUILDTOOLSET_SKIPPED)
            elseif left > 0 then
                status = GetString(SI_FURYSGUILDTOOLSET_ON_COOLDOWN)
            else
                status = GetString(SI_FURYSGUILDTOOLSET_READY_2)
            end
            local posted = self.sv.posted[zoneId]
            local row = { cells = { GetString(SI_LIBFURY_W_ZONE), zone.name
                .. (zoneId == here and (GetString(SI_FURYSGUILDTOOLSET_YOU_ARE_HERE)) or ""), status,
                    left > 0 and U.FormatDuration(left) or "-", posted and U.FormatAgo(posted) or GetString(SI_FURYSGUILDTOOLSET_NEVER),
                    self.sv.score and tostring(self:ZoneJoins(zoneId)) or "-", "" },
                sortKeys = { [4] = left > 0 and left or nil, [5] = posted and -posted or math.huge } }
            local items = {}
            if zoneId == here then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_PUT_THE_AD_IN_CHAT), fn = function() self:PasteAd() end }
            else
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_HERE), fn = function() self:TravelToZone(zoneId) end }
            end
            if self.sv.posted[zoneId] then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_COOLDOWN),
                    fn = function() self.sv.posted[zoneId] = nil; GT.Report:RefreshIfShown() end }
            end
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RESET_ALL_ZONE_TIMERS),
                tip = GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_COOLDOWN_ON_EVERY_ZONE), fn = function() self:ConfirmResetTimers() end }
            if self.sv.skipZones[zoneId] then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_INCLUDE_IN_THE_TOUR),
                    fn = function() self.sv.skipZones[zoneId] = nil; GT.Report:RefreshIfShown() end }
            else
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SKIP_IN_THE_TOUR),
                    fn = function() self.sv.skipZones[zoneId] = true; GT.Report:RefreshIfShown() end }
            end
            rows[#rows + 1] = GT.Report.AddMenu(row, items)
        end
        -- Zones on the world map that the tour leaves out, each with the reason.
        for _, zone in ipairs(self.leftOut or {}) do
            rows[#rows + 1] = { cells = { GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_TOUR), zone.name,
                GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_2), "-", "-", "-", zone.why },
                faded = true,
                tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_TOUR_CAN_ONLY_GO_WHERE) }
        end
    end
    return rows
end

-- A to Z; only the views that are turned on (Removed is always there).
function Recruit:ViewButton()
    local choices = {}
    if self.sv.appLog then
        choices[#choices + 1] = { id = "apps", label = GetString(SI_GUILD_RECRUITMENT_CATEGORY_APPLICATIONS) }
    end
    choices[#choices + 1] = { id = "removed", label = GetString(SI_FURYSGUILDTOOLSET_REMOVED) }
    if self.sv.score then
        choices[#choices + 1] = { id = "score", label = GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD) }
    end
    choices[#choices + 1] = { id = "zones", label = GetString(SI_FURYSGUILDTOOLSET_ZONES_2) }
    local current = self.view
    if (current == "apps" and not self.sv.appLog) or (current == "score" and not self.sv.score) then
        current = "zones"
    end
    local button = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_VIEW_2), choices, current,
        GetString(SI_FURYSGUILDTOOLSET_ZONES_ZONE_ADS_THE_TOUR_WHISPER),
        function(id) self:SetView(id) end)   -- SetView also sets up the search box for the view
    return button
end

-- Opens the game's own guild invite box (name box with friend / recent-name suggestions). Its OK calls
-- GuildInvite, which the Applications log hook records as Invited.
function Recruit:InviteButton(guildId)
    return { label = GetString(SI_FURYSGUILDTOOLSET_INVITE_2), tip = function()
            return string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_GUILD_INVITE), U.GuildName(guildId or self:GuildId()))
        end,
        fn = function()
            local g = guildId or self:GuildId()
            ZO_Dialogs_ShowDialog("GUILD_INVITE", g, { mainTextParams = { GetGuildName(g) } })
        end }
end

function Recruit:TabFooter()
    if self.view == "apps" and self.sv.appLog then return self:AppFooter() end
    local viewButton = self:ViewButton()
    if self.view == "removed" then return { viewButton, self:InviteButton() } end
    if self.view == "score" and self.sv.score then
        return {
            viewButton,
            self:InviteButton(),
            { label = GetString(SI_FURYSGUILDTOOLSET_SWITCH_AD), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_NEXT_SAVED_AD_IN),
              fn = function() self:SwitchAd() end },
            { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_SCOREBOARD),
                tip = GetString(SI_FURYSGUILDTOOLSET_FORGETS_EVERY_AD_POST_AND_JOIN),
                fn = function() self:ConfirmClearScore() end },
        }
    end
    if not self.sv.enabled then
        local footer = { self:InviteButton(),
            { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_LEADS), tip = GetString(SI_FURYSGUILDTOOLSET_REMOVES_EVERY_LEAD_FROM_THE_LIST),
                fn = function() self:ClearLeads() end } }
        if viewButton then table.insert(footer, 1, viewButton) end
        return footer
    end
    local footer = {
        self:InviteButton(),
        { label = self.touring and (GetString(SI_FURYSGUILDTOOLSET_STOP_TOUR)) or GetString(SI_FURYSGUILDTOOLSET_START_TOUR),
          tip = GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_THE_AD_GOES_IN),
          fn = function() self:ToggleTour() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_PUT_AD_IN_CHAT), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_YOUR_ZONE_AD_IN_THE),
          fn = function() self:PasteAd() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_NEXT_ZONE), tip = GetString(SI_FURYSGUILDTOOLSET_TRAVELS_ONCE_TO_THE_NEXT_READY),
          fn = function() self:TravelNext() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_RESET_ZONE_TIMERS),
            tip = GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_COOLDOWN_ON_EVERY_ZONE_2),
          fn = function() self:ConfirmResetTimers() end },
    }
    -- Only while there are leads, to leave room for Switch ad and Scoreboard.
    if next(self.sv.leadList) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_LEADS),
            tip = GetString(SI_FURYSGUILDTOOLSET_REMOVES_EVERY_LEAD_FROM_THE_LIST), fn = function() self:ClearLeads() end }
    end
    if self:CountAds(self:GuildId()) > 1 then
        table.insert(footer, 4,
            { label = GetString(SI_FURYSGUILDTOOLSET_SWITCH_AD),
                tip = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_AD_IS_IN_USE_CLICK_TO_2), self:AdInUse()) end,
            fn = function() self:SwitchAd() end })
    end
    if viewButton then table.insert(footer, 1, viewButton) end
    -- Seven buttons plus Export / copy fit. With more, Reset zone timers moves to the zone rows'
    -- right-click menu (it is there too).
    if #footer > 7 then
        for i, button in ipairs(footer) do
            if button.label == GetString(SI_FURYSGUILDTOOLSET_RESET_ZONE_TIMERS) then
                table.remove(footer, i)
                break
            end
        end
    end
    -- Seven buttons (with Export / copy) only fit when they are a little narrower.
    if #footer >= 6 then
        for _, button in ipairs(footer) do button.width = 152 end
    end
    return footer
end

-- Clears every zone cooldown by hand, after a confirm.
function Recruit:ConfirmResetTimers()
    local count = 0
    for zoneId in pairs(self.sv.posted) do
        if self:CooldownLeft(zoneId) > 0 then count = count + 1 end
    end
    if count == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_ZONES_ARE_ON_COOLDOWN))
        return
    end
    A.Confirm(GetString(SI_FURYSGUILDTOOLSET_RESET_ZONE_TIMERS),
        string.format(GetString(count == 1 and SI_FURYSGUILDTOOLSET_CLEAR_THE_COOLDOWN_ON_1_ZONE
                or SI_FURYSGUILDTOOLSET_CLEAR_THE_COOLDOWN_ON_N_ZONES),
            count),
        function() self:ResetTimers() end)
end

function Recruit:ResetTimers()
    self.sv.posted = {}
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_TIMERS_RESET_EVERY_ZONE_IS))
    if self:BarWanted() then self:UpdateBar() end   -- only while the bar shows
    GT.Report:RefreshIfShown()
end

function Recruit:ClearLeads()
    self.sv.leadList = {}
    GT.Report:RefreshIfShown()
end

function Recruit:TabExportLines()
    if self.view == "apps" and self.sv.appLog then return self:AppExportLines() end
    if self.view == "removed" then return GT:GetModule("members"):RemovedExportLines("", true) end
    if self.view == "score" and self.sv.score then return self:ScoreExportLines() end
    local lines = { "Type\tName\tDetail" }
    for name, lead in pairs(self.sv.leadList) do lines[#lines + 1] = table.concat({ "Lead", name, lead.text }, "\t") end
    for _,
            job in pairs(self.sv.mailWaiting) do lines[#lines + 1] = table.concat({ "Welcome mail", job.name, U.GuildName(job.guildId) },
                "\t") end
    if self.sv.enabled then
        for _, zone in ipairs(self:Zones()) do
            local at = self.sv.posted[zone.id]
            lines[#lines + 1] = table.concat({ "Zone", zone.name, at and U.FormatDate(at) or "never posted" }, "\t")
        end
    end
    return lines
end

function Recruit:RegisterTab()
    self.tabDef = {
        id = "recruit",
        tip = function() return self:TabTip() end,
        title = function() return self:TabTitle() end,
        GetOffText = function() return self:TabOffText() end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_HELPS_YOU_ADVERTISE_IN_ZONE_CHAT),
            GetString(SI_FURYSGUILDTOOLSET_AN_AD_IS_PUT_IN_YOUR),
            GetString(SI_FURYSGUILDTOOLSET_SAVE_UP_TO_FIVE_ADS_AND),
            GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGES_WELCOME_MAILS_AND_WHISPER),
        },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_WHISPER_LEADS_OR_WELCOME_MAILS),
        searchable = "rows",   -- search box on every view (Applications: its own search)
        GetSummary = function() return self:TabSummary() end,
        columns = function() return self:TabColumns() end,
        GetRows = function() return self:TabRows() end,
        footer = function() return self:TabFooter() end,
        GetExportLines = function() return self:TabExportLines() end,
    }
    GT.Report:RegisterTab(self.tabDef)
end
