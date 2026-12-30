-- Events, the Events tab: its columns, lines, menus, buttons and export.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Events = GT.Events
local Invite = LibFury.Invite
local ROLE_NAME, Norm, Fill = Events.ROLE_NAME, Events.Norm, Events.Fill

Events.columns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_SIGNED_UP_AS), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_THE_ROLE_ON_THE_SIGN_UP) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NAME_ON_SHEET), width = 190, tip = GetString(SI_FURYSGUILDTOOLSET_THE_NAME_ON_THE_SIGN_UP) },
    { title = GetString(SI_LIBFURY_W_ACCOUNT), width = 190, tip = GetString(SI_FURYSGUILDTOOLSET_THEIR_ESO_ACCOUNT_MATCHED_TO_A) },
    -- Their guild rank
    { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 130, tip = GetString(SI_FURYSGUILDTOOLSET_THEIR_RANK_IN_YOUR_GUILD_IN) },
    { title = GetString(SI_FURYSGUILDTOOLSET_STATUS), width = 230, tip = GetString(SI_FURYSGUILDTOOLSET_IN_GROUP_ONLINE_IN_ONE_OF) },
    { title = GetString(SI_LIBFURY_W_GROUP_ROLE), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_THE_ROLE_THEY_PICKED_IN_THE) },
    { title = "CP", width = 70, tip = GetString(SI_FURYSGUILDTOOLSET_THEIR_CHAMPION_POINTS_WHILE_THEY_ARE) },
}

function Events:RegisterTab()
    GT.Report:RegisterTab({
        id = "events",
        title = function() return self:TabTitle() end,
        tip = GetString(SI_FURYSGUILDTOOLSET_SIGN_UPS_FROM_A_SIGN_UP),
        GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)) end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_FILLS_YOUR_GUILD_EVENTS_FROM_DISCORD),
            GetString(SI_FURYSGUILDTOOLSET_FROM_HERE_YOU_CAN_INVITE_EVERYONE),
        },
        emptyText = "",   -- the top line already says how to paste a sheet
        GetSummary = function() return self:TabSummary() end,
        GetRows = function() return self:TabRows() end,
        columns = Events.columns,
        footer = function() return self:TabFooter() end,
        GetExportLines = function() return self:TabExportLines() end,
    })
    -- The Calendar tab (Modules/Calendar.lua) sits right after Events.
    GT.Calendar:RegisterTab()
    -- Auto group has a tab of its own, right after Events, and follows Events' on / off. The weekly
    -- guild mail is on the Communications tab (Crier.lua).
    local function OffText() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)) end
    local function Summary()
        if not self.sv.enabled then return "" end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_BY_CODE_STATE), Invite:StateText())
    end
    GT.Report:RegisterTab({
        id = "group",
        title = function() return self.sv.enabled and Invite:IsOn()
            and GetString(Invite:IsPaused() and SI_FURYSGUILDTOOLSET_AUTO_INVITE_FULL or SI_FURYSGUILDTOOLSET_AUTO_INVITE_ON)
            or GetString(SI_LIBFURY_AUTO_INVITE_2) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_INVITE_BY_CODE_ANYONE_WHO_TYPES),
        GetOffText = OffText,
        GetSummary = Summary,
        GetRows = function() return {} end,
        footer = function() return self:GroupFooter() end,
        GetExportLines = function() return { "Invite by code\t" .. Invite:StateText(), "Code\t" .. Invite:Code() } end,
        SetPanelShown = function(shown, area) return self:GroupPanelShown(shown, area) end,
    })
end

function Events:TabTitle()
    if not self.sv.enabled or not self.sv.event then return GetString(SI_FURYSGUILDTOOLSET_EVENTS_2) end
    local state = self:State()
    return #state.missing > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_EVENTS_3), #state.missing)
        or GetString(SI_FURYSGUILDTOOLSET_EVENTS_2)
end

-- "8:45 PM" (20:45 with the 24-hour clock), or "Wed 8:45 PM" when it isn't today.
local function Clock(ts)
    local text = GT.Theme.Time(ts)
    if os.date("%Y%m%d", ts) ~= os.date("%Y%m%d", GetTimeStamp()) then
        text = GT.Theme.OsDate("%a ", ts) .. text
    end
    return text
end

function Events:TabSummary()
    if not self.sv.enabled then return "" end
    local state = self:State()
    if not state then
        return GetString(SI_FURYSGUILDTOOLSET_COPY_A_SIGN_UP_SHEET_IN)
    end
    local ev = state.ev
    local parts = {}
    local shown = {}
    for _, section in ipairs(ev.sections) do
        if section.kind ~= "out" then shown[#shown + 1] = section end
    end
    -- A sheet with many roles (MT, OT, GH, KH, Plar...) is summed up per group role.
    if #shown > 6 then
        local KIND_NAME = { tank = GetString(SI_FURYSGUILDTOOLSET_TANKS_2), heal = GetString(SI_FURYSGUILDTOOLSET_HEALERS_2), dps = "DPS",
            any = GetString(SI_FURYSGUILDTOOLSET_OTHER_ROLES), standby = GetString(SI_FURYSGUILDTOOLSET_STANDBY) }
        local sums, order = {}, {}
        for _, section in ipairs(shown) do
            local key = section.wait and ("wait " .. section.wait) or section.kind
            local sum = sums[key]
            if not sum then
                local name = section.wait
                    and string.format(GetString(SI_FURYSGUILDTOOLSET_ROLE_WAITLIST), KIND_NAME[section.wait] or section.waitFor)
                    or KIND_NAME[section.kind] or section.name
                sum = { name = name, people = 0, max = nil, here = 0, kind = section.kind }
                sums[key] = sum
                order[#order + 1] = sum
            end
            sum.people = sum.people + #section.people
            if section.max then sum.max = (sum.max or 0) + section.max end
            sum.here = sum.here + state.here[section]
        end
        shown = {}
        for _, sum in ipairs(order) do
            shown[#shown + 1] = { name = sum.name, kind = sum.kind, max = sum.max, people = { n = sum.people }, here = sum.here }
        end
    end
    for _, section in ipairs(shown) do
        local count = section.people.n or #section.people
        local hereCount = section.here or state.here[section]
        local here = section.kind ~= "standby" and string.format(GetString(SI_FURYSGUILDTOOLSET_HERE), hereCount) or ""
        local name = section.flex and string.format(GetString(SI_FURYSGUILDTOOLSET_NAME_ANY_ROLE), section.name) or section.name
        parts[#parts + 1] = string.format("%s %d%s%s", name, count, section.max and ("/" .. section.max) or "", here)
    end
    local line = string.format("|c" .. GT.Theme.HEX.TEXT .. "%s|r%s.  %s.", Events.ShownName(ev.title),
        ev.time and (", " .. Events.ShowTime(ev.time)) or "",
        table.concat(parts, "; "))
    if (ev.minCP or 0) > 0 then
        line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_CP_3), ev.minCP)
    end
    local signup, now = self:NeedText(state, state.openSignup), self:NeedText(state, state.openNow)
    if next(state.openNow) == nil then
        -- No section has a limit (a class with Attendees only): no open slots to show.
    elseif state.mode == "now" then
        line = line
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_NEED_NOW_WHO), now ~= "" and now or GetString(SI_FURYSGUILDTOOLSET_NOBODY))
        if signup ~= "" then
            line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_SLOTS_NOBODY_TOOK_WHAT), signup)
        end
    else
        line = line
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_SIGN_UP_SLOTS_WHAT), signup ~= "" and signup
                or GetString(SI_FURYSGUILDTOOLSET_NONE))
        if state.formUpTs then
            line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_ADS_ASK_FOR_REPLACEMENTS_FROM), Clock(state.formUpTs))
        end
    end
    return line
end

local function CpText(info, minCP)
    if not info.cp then return "" end
    if minCP and minCP > 0 and info.cp < minCP then return "|c" .. GT.Theme.HEX.BAD .. info.cp .. "|r" end
    return tostring(info.cp)
end

-- The Rank column: the rank in a guild you advertise events in, else in the first of your
-- guilds they are in; and, when they are in several, every one of them for the row's tip.
function Events:RankText(account, index)
    local known = account and index[Norm(account)]
    if not known or #known.ranks == 0 then return "", nil end
    local pick = known.ranks[1]
    for _, r in ipairs(known.ranks) do
        if self.sv.adGuilds[r.guildId] then pick = r; break end
    end
    if #known.ranks == 1 then return pick.rank, nil end
    local all = {}
    for _,
            r in ipairs(known.ranks) do all[#all + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_IN_GUILD), r.rank,
                U.GuildName(r.guildId)) end
    return pick.rank, string.format(GetString(SI_FURYSGUILDTOOLSET_RANKS_LIST_PERIOD), table.concat(all, ", "))
end

function Events:TabRows()
    if not self.sv.enabled then return {} end
    local state = self:State()
    if not state then return {} end
    local rows = {}
    local minCP = state.ev.minCP
    for _, info in ipairs(state.entries) do
        local person = info.person
        local onSheet = Events.ShownName(person.raw)
        local accountText = info.account or "|c" .. GT.Theme.HEX.SUB .. "?|r"
        local tip
        if info.how == "name" then
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_WAS_MATCHED_TO_BY_NAME_RIGHT), onSheet, info.account)
        elseif info.how == "guess" then
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_WAS_MATCHED_TO_THE_ONLY_ACCOUNT), onSheet, info.account)
        elseif info.how == "picked" then
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_MATCHED_TO), onSheet, info.account)
        end
        if (minCP or 0) > 0 and info.cp and info.cp < minCP then
            tip = (tip and (tip .. "\n") or "") .. string.format(GetString(SI_FURYSGUILDTOOLSET_UNDER_THE_CP_REQUIREMENT), minCP)
        end
        local rank, rankTip = self:RankText(info.account, state.index)
        if rankTip then tip = (tip and (tip .. "\n") or "") .. rankTip end
        if info.section.waitFor then
            tip = (tip and (tip .. "\n") or "")
                .. string.format(GetString(SI_FURYSGUILDTOOLSET_ON_THE_WAITLIST_NEXT_IN_LINE), info.section.waitFor, info.section.waitFor)
        elseif info.section.flex then
            tip = (tip and (tip .. "\n") or "") .. GetString(SI_FURYSGUILDTOOLSET_STANDBY_CAN_PLAY_ANY_ROLE_AND)
        end
        local row = {
            cells = { info.section.name, onSheet, accountText, rank, info.statusText, info.groupRole
                and (ROLE_NAME[info.groupRole] or "-") or "", CpText(info, minCP) },
            tooltip = tip,
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, self:MenuItems(info, state))
    end
    for _, info in ipairs(state.walkIns) do
        local rank, rankTip = self:RankText(info.account, state.index)
        local row = {
            cells = { GetString(SI_FURYSGUILDTOOLSET_NOT_SIGNED_UP), "", info.account, rank, GetString(SI_FURYSGUILDTOOLSET_IN_GROUP),
                ROLE_NAME[info.groupRole] or "-", CpText(info, minCP) },
            tooltip = GetString(SI_FURYSGUILDTOOLSET_IN_YOUR_GROUP_BUT_NOT_ON) .. (rankTip and ("\n" .. rankTip) or ""),
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, GT.Report.ContactItems(info.account))
    end
    return rows
end

function Events:MenuItems(info, state)
    local items = {}
    local account = info.account
    local values = self:Values(state, info.person.base)
    if account and account ~= GetDisplayName() then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), account),
            fn = function() A.Warn(account, "", Fill(self.sv.whisperText, values), "whisper") end }
        if not info.inGroup then
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_NAME_TO_THE_GROUP), account),
                fn = function() self:Invite(account) end }
        end
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), account),
            fn = function() A.Warn(account, Fill(self.sv.mailSubject, values), Fill(self.sv.mailText, values), "mail") end }
    end
    if account then items[#items + 1] = GT.Report.CopyItem(account) end
    -- The Members tab's other items (friend, travel, raffle tickets...).
    if account and account ~= GetDisplayName() then
        items[#items + 1] = { inPlace = true, expand = function() return GT.modules.members:EventItems(account) end }
    end
    if info.person.base ~= "" and info.person.base ~= account then
        items[#items + 1] = GT.Report.CopyItem(info.person.base)
    end
    if info.how ~= "picked" and not info.person.account then
        -- The suggestions are worked out only when the right-click menu opens. The menu shows the same
        -- lines as before.
        items[#items + 1] = { inPlace = true, expand = function()
            local found = {}
            for _, name in ipairs(self:Suggestions(info.person, state.index)) do
                if name ~= account then
                    found[#found + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SET_ACCOUNT) .. name,
                        fn = function() self:SetAccount(info.person, name) end }
                end
            end
            return found
        end }
    end
    items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SET_ACCOUNT_TYPE_IT),
        tip = GetString(SI_FURYSGUILDTOOLSET_TYPE_THEIR_ACCOUNT_IT_S_CHECKED), fn = function() self:AskAccount(info.person, account) end }
    if info.how == "picked" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_FORGET_THE_ACCOUNT_FOR) .. info.person.base,
            fn = function() self:SetAccount(info.person, "") end }
    end
    -- Kick and Kick and blacklist, worked out when the menu opens.
    if account and account ~= GetDisplayName() then
        -- Set rank, for each guild where you may change their rank. Promote, Demote, Edit note and the
        -- rest, as on the Members tab.
        items[#items + 1] = { expand = function() return GT.modules.members:EventGuildItems(account) end }
        items[#items + 1] = { expand = function() return GT.Report.RankItems(account) end }
        items[#items + 1] = { expand = function() return GT.Report.RemoveItems(account) end }
    end
    return items
end

function Events:TabFooter()
    if not self.sv.enabled then return {} end
    -- Advertise, Copy for Discord and Group Finder are one Find people menu.
    return {
        { label = GetString(SI_FURYSGUILDTOOLSET_PASTE_SIGN_UPS), width = 150, main = true,
            tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_BOX_TO_PASTE_A), fn = function() self:AskPaste() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_INVITE_ONLINE), width = 140,
            tip = GetString(SI_FURYSGUILDTOOLSET_SENDS_A_GROUP_INVITE_TO_EVERY), fn = function() self:InviteOnline() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_FIND_PEOPLE), width = 150, menu = true,
          tip = GetString(SI_FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS_PUTS_AN_AD),
          fn = function(control) self:FindPeopleMenu(control) end },
        -- Copy for ESO Logs is its own button, not in Find people.
        { label = GetString(SI_FURYSGUILDTOOLSET_COPY_FOR_ESO_LOGS), width = 170,
          tip = GetString(SI_FURYSGUILDTOOLSET_THE_LINE_FOR_THE_ESO_LOGS),
          fn = function() self:CopyForEsoLogs() end },
        -- 2026-12-17: Auto invite on/off from here too, the same switch as the Auto invite tab's Turn
        -- on / Turn off.
        { label = Invite:IsOn() and (GetString(SI_FURYSGUILDTOOLSET_TURN_OFF_AUTO_INVITE))
            or GetString(SI_FURYSGUILDTOOLSET_TURN_ON_AUTO_INVITE), width = 190,
          tip = GetString(SI_FURYSGUILDTOOLSET_TURNS_AUTO_INVITE_ON_AS_FILL),
          -- From the Events tab it fills the event's group, so Fill to switches to The event's group
          -- (it kept the last pick from the Auto invite tab, a Group of 4, and stopped at 4). With no
          -- event pasted it goes as Fill to says.
          fn = function()
              if Invite:IsOn() then Invite:TurnOff() return end
              if Invite:Event() then Invite:SetFill("event") end
              Invite:TurnOn()
          end },
        { label = GetString(SI_LIBFURY_W_CLEAR), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_EVENT_SHOWN_NOW_FOR),
            fn = function() self:ClearEvent() end },
    }
end

function Events:TabExportLines()
    local lines = { "Signed up as\tDiscord name\tAccount\tRank\tStatus\tGroup role\tCP" }
    local state = self.sv.enabled and self:State()
    if not state then return lines end
    local function Plain(text) return (tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")) end
    for _, info in ipairs(state.entries) do
        lines[#lines + 1] = table.concat({ info.section.name, info.person.raw, info.account or "",
            (self:RankText(info.account, state.index)), Plain(info.statusText),
            info.groupRole and (ROLE_NAME[info.groupRole] or "") or "", info.cp and tostring(info.cp) or "" }, "\t")
    end
    for _, info in ipairs(state.walkIns) do
        lines[#lines + 1] = table.concat({ "Not signed up", "", info.account, (self:RankText(info.account, state.index)), "In group",
                ROLE_NAME[info.groupRole] or "", info.cp and tostring(info.cp) or "" },
            "\t")
    end
    return lines
end
