-- This addon's tiles in Fury's Command Center (an optional addon): pending guild applications,
-- new bank alerts, and bank alerts still waiting for a warn or a demote. The Command Center
-- counts them every few seconds and shows them on its strip and on this addon's card.
-- Without the Command Center installed, nothing here runs.
local GT = FurysGuildToolset
if not FurysCommandCenter then return end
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

------------------------------------------------------------------------------
-- D1a: pending guild applications, in every guild you are in
------------------------------------------------------------------------------
local function Applications()
    local total, counts = 0, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local n = GetGuildFinderNumGuildApplications(guildId) or 0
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
            local n = GetGuildFinderNumGuildApplications(guildId) or 0
            if not best or n > most then best, most = guildId, n end
        end
    end
    return best
end

CC:RegisterTile({
    id = "FurysGuildToolset.applications",
    addon = ADDON,
    name = "Pending applications",
    glyph = "EsoUI/Art/MainMenu/menuBar_guilds_up.dds",
    essential = true,
    order = 10,
    count = function() return (Applications()), "warn" end,
    line = function()
        local total, counts = Applications()
        if total == 0 then return "No pending applications" end
        return string.format("%d pending %s (%s)", total, Plural(total, "application", "applications"), PerGuild(counts))
    end,
    tip = "Players waiting for an answer to their application to one of your guilds. Click to open the game's Applications page for the guild with the most, where you accept or decline them; with none waiting, a click opens Fury's Guild Toolset. Shift+click to pick another guild.",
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
                local n = GetGuildFinderNumGuildApplications(guildId) or 0
                items[#items + 1] = { string.format("Applications: %s (%d)", U.GuildName(guildId), n), function() OpenApplications(guildId) end }
            end
        end
        return items
    end,
})

------------------------------------------------------------------------------
-- D1b: bank alerts you haven't looked at yet; D1c: open bank alerts waiting for a warn or demote
------------------------------------------------------------------------------
local function Bank() return GT.modules.bank end

local function OpenCases()
    local bank = Bank()
    local list, counts = {}, {}
    if not (bank.sv and bank.sv.enabled) then return list, counts end
    for _, case in ipairs(bank.sv.cases) do
        if case.status == "open" and (case.severity or 0) >= 1 and GT:IsAlertGuild(case.guildId) then
            list[#list + 1] = case
            counts[case.guildId] = (counts[case.guildId] or 0) + 1
        end
    end
    return list, counts
end

local function NewAlerts()
    local bank = Bank()
    if not (bank.sv and bank.sv.enabled) then return 0 end
    return bank:CountNew()
end

CC:RegisterTile({
    id = "FurysGuildToolset.bankAlerts",
    addon = ADDON,
    name = "New bank alerts",
    glyph = "EsoUI/Art/Icons/servicemappins/servicepin_bank.dds",
    essential = true,
    order = 20,
    count = function() return NewAlerts(), "bad" end,
    line = function()
        local bank = Bank()
        if not (bank.sv and bank.sv.enabled) then return "Bank alerts are turned off" end
        local n = NewAlerts()
        if n == 0 then return "No new bank alerts" end
        return string.format("%d new bank %s", n, Plural(n, "alert", "alerts"))
    end,
    tip = "Members who took more from a guild bank than your limits allow, that you haven't seen yet. Click to open the Bank alerts tab.",
    open = function() GT.Report:Show("bank") end,
})

CC:RegisterTile({
    id = "FurysGuildToolset.actionDue",
    addon = ADDON,
    name = "Warn or demote due",
    glyph = "EsoUI/Art/Guild/tabIcon_ranks_up.dds",
    essential = true,
    order = 30,
    count = function() return #(OpenCases()), "warn" end,
    line = function()
        local list, counts = OpenCases()
        if #list == 0 then return "No warn or demote waiting" end
        return string.format("%d %s waiting for a warn or demote (%s)", #list, Plural(#list, "member", "members"), PerGuild(counts))
    end,
    tip = function()
        local list = OpenCases()
        if #list == 0 then return "Bank alerts you haven't warned, demoted, kicked or dismissed yet. None right now." end
        local lines = { "Bank alerts you haven't dealt with yet:" }
        for i, case in ipairs(list) do
            if i > 8 then lines[#lines + 1] = string.format("...and %d more", #list - 8); break end
            lines[#lines + 1] = string.format("%s (%s): %s", case.name, case.guildName or U.GuildName(case.guildId), SEVERITY_WORD[case.severity] or "warn")
        end
        lines[#lines + 1] = "Click to open the Bank alerts tab, then right-click a row."
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("bank") end,
})
