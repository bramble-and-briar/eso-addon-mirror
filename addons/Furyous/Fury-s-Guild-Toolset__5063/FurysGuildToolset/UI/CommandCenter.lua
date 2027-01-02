-- This addon's tiles, named buttons and "Coming up" lines for Fury's Command Center (an optional
-- addon). Without the Command Center installed, nothing here runs.

local GT = FurysGuildToolset
if not FurysCommandCenter then return end
GT.ccInner = {}   -- what the two Command Center files share
local I = GT.ccInner
local CC = FurysCommandCenter
local U = GT.Util
local ADDON = GT.Theme.MENU_NAME

local SEVERITY_WORD = { [1] = "warn", [2] = "demote", [3] = "kick" }

-- "nUber 2, Other 1" from { [guildId] = n }.
local function PerGuild(counts)
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local n = counts[guildId]
        if n and n > 0 then parts[#parts + 1] = U.GuildName(guildId) .. " " .. n end
    end
    return table.concat(parts, ", ")
end

local function Plural(n, one, many) return n == 1 and one or many end

-- D1a: pending guild applications, in every guild you are in
local function Applications()
    local total, counts = 0, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local n = GetGuildFinderNumGuildApplications(guildId)
        counts[guildId] = n
        total = total + n
    end
    return total, counts
end

-- Opens the game's own Guild > Recruitment > Applications page for one guild, where you accept
-- or decline them (the same page the game's notification opens).
local function OpenApplications(guildId)
    for index = 1, GetNumGuilds() do
        if GetGuildId(index) == guildId then GUILD_SELECTOR:SelectGuildByIndex(index) end
    end
    GUILD_RECRUITMENT_KEYBOARD:ShowApplicationsList()
    MAIN_MENU_KEYBOARD:ShowSceneGroup("guildsSceneGroup", "guildRecruitmentKeyboard")
end

-- The guild to open on a click: the one with the most applications, else the first you can
-- manage applications in.
local function BestGuild()
    local best, most = nil, 0
    for _, guildId in ipairs(U.GetGuildIds()) do
        if DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_MANAGE_APPLICATIONS) then
            local n = GetGuildFinderNumGuildApplications(guildId)
            if not best or n > most then best, most = guildId, n end
        end
    end
    return best
end

CC:RegisterTile({
    id = "FurysGuildToolset.applications",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_PENDING_APPLICATIONS_2),
    glyph = "EsoUI/Art/MainMenu/menuBar_guilds_up.dds",
    essential = true,
    order = 10,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_REVIEW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_APPLICATIONS_PAGE) },
    count = function() return (Applications()), "warn" end,
    line = function()
        local total, counts = Applications()
        if total == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_PENDING_APPLICATIONS) end
        return string.format(GetString(Plural(total, SI_FURYSGUILDTOOLSET_PENDING_1_APPLICATION,
                SI_FURYSGUILDTOOLSET_PENDING_N_APPLICATIONS)),
            total, PerGuild(counts))
    end,
    tip = GetString(SI_FURYSGUILDTOOLSET_PLAYERS_WAITING_FOR_AN_ANSWER_TO),
    open = function()
        -- with applications waiting, the game's Applications page; with none, this addon's window
        local total = Applications()
        local guildId = total > 0 and BestGuild()
        if guildId then
            OpenApplications(guildId)
        else
            GT.Report:Show()
        end
    end,
    menu = function()
        local items = {}
        for _, guildId in ipairs(U.GetGuildIds()) do
            if DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_MANAGE_APPLICATIONS) then
                local n = GetGuildFinderNumGuildApplications(guildId)
                items[#items + 1] = { string.format(GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_4), U.GuildName(guildId), n),
                    function() OpenApplications(guildId) end }
            end
        end
        return items
    end,
})

-- D1b: bank alerts you haven't looked at yet; D1c: open bank alerts waiting for a warn or demote
local function Bank() return GT.modules.bank end

local function OpenCases()
    local bank = Bank()
    local list, counts = {}, {}
    if not (bank.sv and bank.sv.enabled) then return list, counts end
    for _, case in ipairs(bank.sv.cases) do
        -- Not the ones "Mark all seen" on the Bank tab set aside (case.quiet)
        if case.status == "open" and not case.quiet and (case.severity or 0) >= 1 and GT:IsAlertGuild(case.guildId) then
            list[#list + 1] = case
            counts[case.guildId] = (counts[case.guildId] or 0) + 1
        end
    end
    return list, counts
end

GT.BankTileChanged = function() CC:Changed("FurysGuildToolset.actionDue") end

local function NewAlerts()
    local bank = Bank()
    if not (bank.sv and bank.sv.enabled) then return 0 end
    return bank:CountNew()
end

CC:RegisterTile({
    id = "FurysGuildToolset.bankAlerts",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_NEW_BANK_ALERTS),
    glyph = "EsoUI/Art/Icons/servicemappins/servicepin_bank.dds",
    essential = true,
    order = 20,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_REVIEW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_BANK_TAB) },
    count = function() return NewAlerts(), "bad" end,
    line = function()
        local bank = Bank()
        if not (bank.sv and bank.sv.enabled) then
            return GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_ARE_TURNED_OFF)
        end
        local n = NewAlerts()
        if n == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_NEW_BANK_ALERTS) end
        return string.format(GetString(Plural(n, SI_FURYSGUILDTOOLSET_NEW_BANK_1_ALERT, SI_FURYSGUILDTOOLSET_NEW_BANK_N_ALERTS)), n)
    end,
    tip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_TOOK_MORE_FROM_A),
    open = function() GT.Report:Show("bank") end,
})

CC:RegisterTile({
    id = "FurysGuildToolset.actionDue",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_WARN_OR_DEMOTE_DUE),
    glyph = "EsoUI/Art/Guild/tabIcon_ranks_up.dds",
    essential = true,
    order = 30,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_REVIEW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_BANK_TAB_WHERE_YOU) },
    count = function() return #(OpenCases()), "warn" end,
    line = function()
        local list, counts = OpenCases()
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_WARN_OR_DEMOTE_WAITING) end
        return string.format(GetString(Plural(#list, SI_FURYSGUILDTOOLSET_WAITING_FOR_A_WARN_OR_DEMOTE_1_MEMBER,
                SI_FURYSGUILDTOOLSET_WAITING_FOR_A_WARN_OR_DEMOTE_N_MEMBERS)),
            #list, PerGuild(counts))
    end,
    tip = function()
        local list = OpenCases()
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_YOU_HAVEN_T_WARNED) end
        local lines = { GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_YOU_HAVEN_T_DEALT) }
        for i, case in ipairs(list) do
            if i > 8 then
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_2), #list - 8)
                break
            end
            lines[#lines + 1] = string.format("%s (%s): %s", case.name, case.guildName or U.GuildName(case.guildId),
                SEVERITY_WORD[case.severity] or "warn")
        end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BANK_TAB)
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("bank") end,
})

-- Every "new" count on a Guild Toolset tab also shows here. Bank already had its line; these two are
-- Bad Guys (new bank hoppers) and History (automatic actions to review). Both on at install, like New
-- bank alerts.
local function NewHoppers()
    local hoppers = GT.modules.hoppers
    if not (hoppers and hoppers.sv and hoppers.sv.enabled) then return nil end
    return hoppers:OpenRecords()
end

CC:RegisterTile({
    id = "FurysGuildToolset.newHoppers",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_NEW_BANK_HOPPERS),
    glyph = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds",
    essential = true,
    order = 22,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_REVIEW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_BAD_GUYS_TAB_WHERE) },
    count = function()
        local list = NewHoppers()
        return list and #list or 0, "bad"
    end,
    line = function()
        local list = NewHoppers()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPER_REPORT_IS_TURNED_OFF) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_NEW_BANK_HOPPERS) end
        if #list == 1 then
            local r = list[1]
            return string.format(GetString(SI_FURYSGUILDTOOLSET_N1_NEW_BANK_HOPPER_LEFT_AFTER), r.name, r.guildName
                or U.GuildName(r.guildId), U.FormatDuration(r.leaveTs - r.joinTs))
        end
        local counts = {}
        for _, r in ipairs(list) do counts[r.guildId] = (counts[r.guildId] or 0) + 1 end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_NEW_BANK_HOPPERS_2), #list, PerGuild(counts))
    end,
    tip = function()
        local list = NewHoppers()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_JOINED_ONE_OF_YOUR) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_JOINED_ONE_OF_YOUR_2) end
        local lines = { GetString(SI_FURYSGUILDTOOLSET_JOINED_AND_LEFT_AGAIN_SOON_AFTER) }
        for i, r in ipairs(list) do
            if i > 8 then
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_2), #list - 8)
                break
            end
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LEFT_AFTER), r.name, r.guildName or U.GuildName(r.guildId),
                U.FormatDuration(r.leaveTs - r.joinTs))
        end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BAD_GUYS)
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("watchlist") end,
})

CC:RegisterTile({
    id = "FurysGuildToolset.autoReview",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_TO_REVIEW),
    glyph = "EsoUI/Art/MainMenu/menuBar_journal_up.dds",
    essential = true,
    order = 24,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_REVIEW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_HISTORY_ON_THE_AUTO_CATEGORY) },
    count = function() return GT.AutoLog:CountNew(), "warn" end,
    line = function()
        local n = GT.AutoLog:CountNew()
        if n == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_AUTOMATIC_ACTIONS_TO_REVIEW) end
        local newest = GT.AutoLog:NewestNewText() or ""
        if n == 1 then
            return string.format(GetString(SI_FURYSGUILDTOOLSET_N1_AUTOMATIC_ACTION_TO_REVIEW_NEWEST), newest)
        end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_TO_REVIEW_NEWEST_2), n, newest)
    end,
    tip = GetString(SI_FURYSGUILDTOOLSET_THINGS_GUILD_TOOLSET_DID_ON_ITS),
    open = function() GT.AutoLog:ShowNew() end,
})

-- Guild banks, the same lines as the top of the Bank tab: how full each bank is, stacks taken today
-- and put back, the last restack. Starts turned off (not essential). The count is how many banks are
-- nearly full.
local function NearlyFull()
    local capacity = GT.modules.capacity
    local list = {}
    if not (capacity.sv and capacity.sv.enabled) then return list end
    for _, guildId in ipairs(U.GetGuildIds()) do
        local used, size = capacity:GetCount(guildId)
        if used and GT:IsAlertGuild(guildId) and math.floor(used * 100 / size) >= capacity:AlertAt(guildId) then
            list[#list + 1] = guildId
        end
    end
    return list
end

CC:RegisterTile({
    id = "FurysGuildToolset.guildBanks",
    addon = ADDON,
    name = GetString(SI_LIBFURY_W_GUILD_BANKS),
    glyph = "EsoUI/Art/Icons/servicemappins/servicepin_bank.dds",
    order = 35,
    action = { name = GetString(SI_LIBFURY_W_OPEN), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_BANK_TAB) },
    count = function() return #NearlyFull(), "warn" end,
    line = function()
        local bank = Bank()
        local lines = bank.sv and bank:GuildLines() or {}
        if #lines == 0 then return GetString(SI_FURYSGUILDTOOLSET_BANK_SPACE_BANK_ALERTS_AND_RESTACK) end
        local full = NearlyFull()
        if #full == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_BANK_IS_NEARLY_FULL) end
        local names = {}
        for _, guildId in ipairs(full) do names[#names + 1] = U.GuildName(guildId) end
        return string.format(GetString(Plural(#full, SI_FURYSGUILDTOOLSET_GUILD_NEARLY_FULL_1_BANK,
                SI_FURYSGUILDTOOLSET_GUILD_NEARLY_FULL_N_BANKS)),
            #full, table.concat(names, ", "))
    end,
    tip = function()
        local bank = Bank()
        local lines = bank.sv and bank:GuildLines() or {}
        if #lines == 0 then return GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_BANK_HOW_FULL_IT_2) end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BANK_TAB_2)
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("bank") end,
})

I.PerGuild, I.Plural = PerGuild, Plural
