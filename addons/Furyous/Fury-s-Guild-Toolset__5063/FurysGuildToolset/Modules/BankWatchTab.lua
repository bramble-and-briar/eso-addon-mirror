-- Bank watch, its tab and its settings. See BankWatch.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local BankWatch = GT:GetModule("bank")
local I = BankWatch.inner
local SEVERITY_WARN, SEVERITY_DEMOTE, SEVERITY_KICK, ItemName = I.SEVERITY_WARN, I.SEVERITY_DEMOTE, I.SEVERITY_KICK, I.ItemName
local DayStart = I.DayStart

function BankWatch:GetVisibleCases()
    local list = {}
    for _, case in ipairs(self.sv.cases) do
        -- Alerts that cleared themselves (everything put back whole, e.g. a restack) aren't shown;
        -- they come back if the member takes more and goes over a limit again.
        if case.status ~= "dismissed" and case.status ~= "returned" and GT:IsAlertGuild(case.guildId) then
            list[#list + 1] = case
        end
    end
    -- Newest first, and a row keeps its place when you warn/demote it
    -- (it used to jump to the bottom, which looked like it disappeared).
    table.sort(list, function(a, b)
        if a.lastTs ~= b.lastTs then return a.lastTs > b.lastTs end
        return (a.firstTs or 0) > (b.firstTs or 0)
    end)
    return list
end

-- An open alert you haven't looked at yet.
function BankWatch:IsNew(case)
    return case.status == "open" and not case.seen
end

function BankWatch:CountNew()
    local n = 0
    for _, case in ipairs(self.sv.cases) do
        if self:IsNew(case) and GT:IsAlertGuild(case.guildId) then n = n + 1 end
    end
    return n
end

-- Called when you leave the Bank tab or close the window: what you saw is no longer new.
function BankWatch:MarkShownSeen()
    for _, case in ipairs(self:GetVisibleCases()) do case.seen = true end
end

function BankWatch:CountOpen()
    local n = 0
    for _, case in ipairs(self.sv.cases) do
        if case.status == "open" and GT:IsAlertGuild(case.guildId) then n = n + 1 end
    end
    return n
end

-- The columns, the same look as the Members tab (click a heading to sort).
function BankWatch:TabColumns()
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_NEW_2), width = 44, tip = GetString(SI_FURYSGUILDTOOLSET_NEW_YOU_HAVEN_T_SEEN_THIS) },
        { title = GetString(SI_FURYSGUILDTOOLSET_ALERT_LEVEL), width = 90,
            tip = GetString(SI_FURYSGUILDTOOLSET_WHICH_OF_YOUR_LIMITS_THEY_WENT) },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 160 },
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 140 },
        { title = GetString(SI_FURYSGUILDTOOLSET_TOOK_2), width = 100, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN_OR_HOW_MANY_ITEMS) },
        { title = GetString(SI_FURYSGUILDTOOLSET_STACKS_2), width = 64, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_STACKS_WERE_TAKEN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_BACK), width = 56, tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_THEY_DON) },
        { title = GetString(SI_FURYSGUILDTOOLSET_PARTLY), width = 60,
            tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_PUT_BACK_PARTLY_USED_THEY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST), width = 96, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_AGO_THEY_LAST_TOOK) },
    }
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_STATE), width = math.max(120, 1140 - used),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_HAS_BEEN_DONE_ABOUT_IT) }
    return columns
end

function BankWatch:TabRows()
    local rows = {}
    for _, case in ipairs(self:GetVisibleCases()) do rows[#rows + 1] = self:GetCaseRow(case) end
    return rows
end

function BankWatch:TabExportLines()
    local lines = { "Severity\tStatus\tGuild\tMember\tRank when flagged\tType\tAmount counted\tStacks taken\tItems taken\tPut back " ..
        "whole\tPut back partly\tFirst\tLast\tItems" }
    local names = { [SEVERITY_WARN] = "Warn", [SEVERITY_DEMOTE] = "Demote", [SEVERITY_KICK] = "Kick" }
    for _, case in ipairs(self:GetVisibleCases()) do
        local returns = self:GetCaseReturns(case)
        local items = {}
        for link, count in pairs(case.items or {}) do items[#items + 1] = count .. "x " .. ItemName(link) end
        lines[#lines + 1] = table.concat({ names[case.severity] or "", case.status, case.guildName, case.name,
            case.rankName or "", case.kind, case.total, returns.stacks or "", returns.items, returns.whole, returns.partial,
            U.FormatDate(case.firstTs), U.FormatDate(case.lastTs), (table.concat(items, ", "):gsub("[\t\n]", " ")) }, "\t")
    end
    return lines
end

-- "Today 23 stacks taken, 6 put back" from the ledger (members your limits watch; ranks and names you
-- ignore are not counted). nil while bank alerts are off.
function BankWatch:TodayText(guildId)
    if not self.sv.enabled then return nil end
    local from, taken, back = DayStart(GetTimeStamp()), 0, 0
    for _, entries in pairs(self.sv.ledger[guildId] or {}) do
        for _, entry in ipairs(entries) do
            local today = entry.kind == "items" and entry.ts >= from
            if today then taken = taken + 1 end
            if today and (entry.ret or 0) >= (entry.qty or 1) then back = back + 1 end
        end
    end
    return string.format(GetString(taken == 1 and SI_FURYSGUILDTOOLSET_TODAY_1_STACK_TAKEN_PUT_BACK
            or SI_FURYSGUILDTOOLSET_TODAY_N_STACKS_TAKEN_PUT_BACK),
        taken, back)
end

-- One line per ticked guild: space, today's withdrawals, last restack. Each part only while its
-- feature is on. Also the Command Center's "Guild banks" tile.
function BankWatch:GuildLines()
    local lines = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local bits = GT:IsAlertGuild(guildId)
            and { GT:GetModule("capacity"):SpaceText(guildId), self:TodayText(guildId), GT:GetModule("restack"):LastText(guildId) } or {}
        local line = {}
        for i = 1, 3 do
            if bits[i] then line[#line + 1] = bits[i] end
        end
        if #line > 0 then
            lines[#lines + 1] = U.GuildName(guildId) .. ": " .. table.concat(line, ".  ") .. "."
        end
    end
    return lines
end

function BankWatch:TabSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            parts[#parts + 1] = U.GuildName(guildId) .. ": " .. self:DescribeLimits(guildId)
        end
    end
    if #parts == 0 then return "" end   -- the tab says so itself (GT:FeatureOffText)
    local lines = self:GuildLines()
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LIMITS_STACKS_PUT_BACK_WHOLE_DON_T), table.concat(parts, ".  "))
    return table.concat(lines, "\n")
end

function BankWatch:RegisterTab()
    GT.Report:RegisterTab({
        id = "bank",
            GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS), true) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_BANK_HOW_FULL_IT),
        title = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_NEW), self:CountNew()) end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_TOOK_MORE_FROM),
            GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_AN_ALERT_TO_WARN),
            GetString(SI_FURYSGUILDTOOLSET_STACKS_A_MEMBER_PUTS_BACK_WHOLE),
            GetString(SI_FURYSGUILDTOOLSET_THE_TOP_LINES_SHOW_EACH_GUILD),
        },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_ONE_IS_OVER_YOUR_LIMITS),
        searchable = "rows",   -- search box on every list tab
        OnLeave = function() self:MarkShownSeen() end,
        GetSummary = function() return self:TabSummary() end,
        columns = function() return self:TabColumns() end,
        GetRows = function() return self:TabRows() end,
        GetExportLines = function() return self:TabExportLines() end,
        footer = {
            { label = GetString(SI_FURYSGUILDTOOLSET_RESCAN_WITH_SETTINGS),
                tip = GetString(SI_FURYSGUILDTOOLSET_CHECKS_THE_BANK_HISTORY_AGAIN_WITH), fn = function() GT:Rescan() end },
            { label = GetString(SI_FURYSGUILDTOOLSET_MARK_ALL_SEEN), tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_THE_NEW_TAG_OFF_EVERY),
                fn = function()
                self:MarkShownSeen()
                -- The button also takes the open alerts off Fury's Command Center ("waiting for a warn
                -- or demote") until one gets worse. Leaving the tab does not.
                for _, case in ipairs(self:GetVisibleCases()) do
                    if case.status == "open" then case.quiet = true end
                end
                GT.BankTileChanged()
                GT.Report:RefreshIfShown()
            end },
            { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALL_OPEN), tip = GetString(SI_FURYSGUILDTOOLSET_HIDES_EVERY_ALERT_YOU_HAVEN_T),
                fn = function()
                A.Confirm(GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALERTS),
                    GetString(SI_FURYSGUILDTOOLSET_DISMISS_EVERY_BANK_ALERT_YOU_HAVEN),
                    function()
                    for _, case in ipairs(self.sv.cases) do
                        if case.status == "open" then self:CloseCase(case, "dismissed") end
                    end
                end)
            end },
            { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_HANDLED),
                tip = GetString(SI_FURYSGUILDTOOLSET_DELETES_ALERTS_THAT_ARE_NO_LONGER),
                fn = function()
                for i = #self.sv.cases, 1, -1 do
                    if self.sv.cases[i].status ~= "open" then table.remove(self.sv.cases, i) end
                end
                GT.Report:RefreshIfShown()
            end },
        },
    })
end

-- Settings

-- Settings for all guilds.
function BankWatch:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ENABLE_BANK_ALERTS), getFunc = LibFury.SvGet(sv, "enabled"),
          setFunc = LibFury.SvSet(sv, "enabled"), default = defaults.enabled, requiresReload = true },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_LIMITS_WHO_TO_IGNORE_MAIL_TEXTS) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_3)),
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_AT_MOST_PER_SESSION), min = 1, max = 20, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_SAFETY_CAP_FOR_AUTO_DEMOTE),
          getFunc = LibFury.SvGet(sv, "autoDemoteMaxPerSession"), setFunc = LibFury.SvSet(sv, "autoDemoteMaxPerSession"),
          default = defaults.autoDemoteMaxPerSession },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_AT_LOGIN_WHEN),
          getFunc = LibFury.SvGet(sv, "openWindowOnLogin"), setFunc = LibFury.SvSet(sv, "openWindowOnLogin"),
          default = defaults.openWindowOnLogin },
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS),
        state = function() return sv.enabled end,
        controls = controls }
end

local function PromotionMailSettings(g, defaults)
    return {
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_ON),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_ON_TIP),
          getFunc = function() return g.promoteMail end, setFunc = function(v) g.promoteMail = v end, default = defaults.promoteMail },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_TIP),
          getFunc = function() return g.promoteText end, setFunc = function(v) g.promoteText = v end, default = defaults.promoteText },
    }
end

-- One guild's bank limits.
local function LimitSettings(defaults, g)
    local list = {
        { type = "header", name = "Bank limits" },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_COUNT_BY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_TAKING_A_STACK_OF_200),
          choices = { GetString(SI_FURYSGUILDTOOLSET_ITEM_QUANTITY), GetString(SI_FURYSGUILDTOOLSET_STACKS_EACH_WITHDRAWAL_1) },
              choicesValues = { "quantity", "withdrawals" },
          getFunc = function() return g.countMode end, setFunc = function(v) g.countMode = v end, default = defaults.countMode },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_COUNT_PER),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_CALENDAR_DAY_EVERYTHING_TAKEN_FROM_MIDNIGHT),
          choices = { GetString(SI_FURYSGUILDTOOLSET_CALENDAR_DAY), GetString(SI_FURYSGUILDTOOLSET_ROLLING_WINDOW_HOURS) },
              choicesValues = { "day", "rolling" },
          getFunc = function() return g.windowMode end, setFunc = function(v) g.windowMode = v end, default = defaults.windowMode },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ROLLING_WINDOW_HOURS), min = 1, max = 168, step = 1,
          getFunc = function() return g.windowHours end, setFunc = function(v) g.windowHours = v end, default = defaults.windowHours,
          disabled = function() return g.windowMode == "day" end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_WARN_AT_0_NEVER),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY), min = 0, max = 1000, step = 1,
          getFunc = function() return g.warnAt end, setFunc = function(v) g.warnAt = v end, default = defaults.warnAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_DEMOTE_AT_0_NEVER),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY_2), min = 0, max = 2000, step = 1,
          getFunc = function() return g.demoteAt end, setFunc = function(v) g.demoteAt = v end, default = defaults.demoteAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_KICK_AT_0_NEVER),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY_3), min = 0, max = 5000, step = 1,
          getFunc = function() return g.kickAt end, setFunc = function(v) g.kickAt = v end, default = defaults.kickAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GOLD_WARN_AT_0_NEVER), min = 0, max = 1000000, step = 1000,
            clampInput = false,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_A_MEMBER_TAKES_FROM_THE),
          getFunc = function() return g.goldWarnAt end, setFunc = function(v) g.goldWarnAt = v end, default = defaults.goldWarnAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEMOTE_AT_0_NEVER), min = 0, max = 5000000, step = 1000,
            clampInput = false,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN_FROM_THE_GUILD_BANK),
          getFunc = function() return g.goldDemoteAt end, setFunc = function(v) g.goldDemoteAt = v end, default = defaults.goldDemoteAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GOLD_KICK_AT_0_NEVER), min = 0, max = 10000000, step = 1000,
            clampInput = false,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN_FROM_THE_GUILD_BANK_2),
          getFunc = function() return g.goldKickAt end, setFunc = function(v) g.goldKickAt = v end, default = defaults.goldKickAt },
        { type = "header", name = "Bank: who to ignore" },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_IGNORE_THESE_RANKS), text = "" },
    }
    return list
end

-- Who a guild's bank alerts leave out by name, and what is done and mailed.
local function ActionSettings(defaults, g, rankChoices, rankValues)
    local rest = {
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_IGNORE_THESE_NAMES),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_COMMA_OR_LINE_SEPARATED_FOR_EXAMPLE),
          isMultiline = true, getFunc = function() return g.excludeNames end, setFunc = function(v) g.excludeNames = v end },
        { type = "header", name = "Bank: actions and mail" },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WARN_BY_2),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_RIGHT_CLICK_MENU_ON_A),
            choices = { GetString(SI_FURYSGUILDTOOLSET_WHISPER_YOU_PRESS_ENTER), GetString(SI_FURYSGUILDTOOLSET_MAIL_YOU_PRESS_SEND) },
          choicesValues = { "whisper", "mail" }, getFunc = function() return g.warnMethod end,
          setFunc = function(v) g.warnMethod = v end, default = defaults.warnMethod },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WARNING_TEXT), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NAME_AMOUNT_GUILD_HOURS_OF_THE),
          getFunc = function() return g.warnText end, setFunc = function(v) g.warnText = v end, default = defaults.warnText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_2), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_AFTER_YOU_CONFIRM_DEMOTE_OR),
          getFunc = function() return g.demoteText end, setFunc = function(v) g.demoteText = v end, default = defaults.demoteText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BANK_RULES_FOR), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_LEAVE_EMPTY_TO_USE_YOUR_CRIER),
          getFunc = function() return g.rulesText end, setFunc = function(v) g.rulesText = v end, default = defaults.rulesText },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_TO), choices = rankChoices, choicesValues = rankValues,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_RANK_DEMOTE_AND_AUTO_DEMOTE),
          getFunc = function() return g.demoteToRank end, setFunc = function(v) g.demoteToRank = v end, default = defaults.demoteToRank },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_AT_THE_DEMOTE_THRESHOLD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_DEMOTES_AUTOMATICALLY_NO_DIALOG_WHEN_SOMEONE),
          getFunc = function() return g.autoDemote end,
          setFunc = function(v) g.autoDemote = v; if v then g.autoDemoteSince = GetTimeStamp() end end, default = defaults.autoDemote },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_AN_AUTO_DEMOTE_THE_DEMOTION),
          getFunc = function() return g.autoDemoteMail end, setFunc = function(v) g.autoDemoteMail = v end,
          default = defaults.autoDemoteMail, disabled = function() return not g.autoDemote end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_NOTE_THE_REASON_IN_THEIR_GUILD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_AN_AUTO_DEMOTE_ADDS_ONE),
          getFunc = function() return g.autoDemoteNote end, setFunc = function(v) g.autoDemoteNote = v end,
          default = defaults.autoDemoteNote, disabled = function() return not g.autoDemote end },
    }
    return rest
end

-- One guild's bank alert settings, inside that guild's Rules submenu.
function BankWatch:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local rankChoices, rankValues = { GetString(SI_FURYSGUILDTOOLSET_ONE_RANK_DOWN) }, { 0 }
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        rankChoices[#rankChoices + 1] = string.format("%d %s", rankIndex, GetFinalGuildRankName(guildId, rankIndex))
        rankValues[#rankValues + 1] = rankIndex
    end
    local list = LimitSettings(defaults, g)
    -- One checkbox per rank of this guild, top rank first.
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        local rankId = GetGuildRankId(guildId, rankIndex)
        list[#list + 1] = { type = "checkbox", name = string.format("%d %s", rankIndex, GetFinalGuildRankName(guildId, rankIndex)),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_NEVER_FLAG_THIS_RANK),
          getFunc = function() return g.ignoreRanks and g.ignoreRanks[rankId] or false end,
          setFunc = function(v)
              g.ignoreRanks = g.ignoreRanks or {}
              g.ignoreRanks[rankId] = v or nil
          end,
          default = rankIndex <= defaults.excludeTopRanks }
    end
    local rest = ActionSettings(defaults, g, rankChoices, rankValues)
    for _, part in ipairs({ list, rest, PromotionMailSettings(g, defaults) }) do
        for _, control in ipairs(part) do controls[#controls + 1] = control end
    end
end
