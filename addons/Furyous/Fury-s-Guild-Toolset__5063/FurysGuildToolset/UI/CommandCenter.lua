-- This addon's tiles in Fury's Command Center (an optional addon): pending guild applications,
-- new bank alerts, and bank alerts still waiting for a warn or a demote (on at install), and since
-- 1.34.36 inactive members, watched players who joined, the raffle, and anniversaries waiting,
-- and since 1.34.38 trader sales this week (off until you turn them on in the Command Center's
-- settings). 1.34.62: named buttons for the Command Center's Bridge tab, and guild events and
-- raffle times for its "Coming up" list (at the end of this file). The Command Center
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
    name = "Pending applications",
    glyph = "EsoUI/Art/MainMenu/menuBar_guilds_up.dds",
    essential = true,
    order = 10,
    action = { name = "Review", tip = "Opens the game's Applications page for the guild with the most waiting, where you accept or decline them." },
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
                local n = GetGuildFinderNumGuildApplications(guildId)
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
    action = { name = "Review", tip = "Opens the Bank tab." },
    count = function() return NewAlerts(), "bad" end,
    line = function()
        local bank = Bank()
        if not (bank.sv and bank.sv.enabled) then return "Bank alerts are turned off" end
        local n = NewAlerts()
        if n == 0 then return "No new bank alerts" end
        return string.format("%d new bank %s", n, Plural(n, "alert", "alerts"))
    end,
    tip = "Members who took more from a guild bank than your limits allow, that you haven't seen yet. Click to open the Bank tab.",
    open = function() GT.Report:Show("bank") end,
})

CC:RegisterTile({
    id = "FurysGuildToolset.actionDue",
    addon = ADDON,
    name = "Warn or demote due",
    glyph = "EsoUI/Art/Guild/tabIcon_ranks_up.dds",
    essential = true,
    order = 30,
    action = { name = "Review", tip = "Opens the Bank tab, where you right-click a row to warn, demote or dismiss." },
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
        lines[#lines + 1] = "Click to open the Bank tab, then right-click a row."
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("bank") end,
})

------------------------------------------------------------------------------
-- 2026.12.13.26 (Albert): every "new" count on a Guild Toolset tab also shows here. Bank already
-- had its line; these two are Bad Guys (new bank hoppers) and History (automatic actions to
-- review). Both on at install, like New bank alerts.
------------------------------------------------------------------------------
local function NewHoppers()
    local hoppers = GT.modules.hoppers
    if not (hoppers and hoppers.sv and hoppers.sv.enabled) then return nil end
    return hoppers:OpenRecords()
end

CC:RegisterTile({
    id = "FurysGuildToolset.newHoppers",
    addon = ADDON,
    name = "New bank hoppers",
    glyph = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds",
    essential = true,
    order = 22,
    action = { name = "Review", tip = "Opens the Bad Guys tab, where you blacklist or dismiss them." },
    count = function()
        local list = NewHoppers()
        return list and #list or 0, "bad"
    end,
    line = function()
        local list = NewHoppers()
        if not list then return "Bank hopper report is turned off" end
        if #list == 0 then return "No new bank hoppers" end
        if #list == 1 then
            local r = list[1]
            return string.format("1 new bank hopper: %s left %s after %s", r.name, r.guildName or U.GuildName(r.guildId), U.FormatDuration(r.leaveTs - r.joinTs))
        end
        local counts = {}
        for _, r in ipairs(list) do counts[r.guildId] = (counts[r.guildId] or 0) + 1 end
        return string.format("%d new bank hoppers (%s)", #list, PerGuild(counts))
    end,
    tip = function()
        local list = NewHoppers()
        if not list then return "Members who joined one of your guilds and left again soon after. Turn on \"Enable hopper report\" in Guild Toolset settings > Bank hoppers and watchlist." end
        if #list == 0 then return "Members who joined one of your guilds and left again soon after, often to empty the bank, that you haven't blacklisted or dismissed yet. None right now." end
        local lines = { "Joined and left again soon after, nothing done yet:" }
        for i, r in ipairs(list) do
            if i > 8 then lines[#lines + 1] = string.format("...and %d more", #list - 8); break end
            lines[#lines + 1] = string.format("%s left %s after %s", r.name, r.guildName or U.GuildName(r.guildId), U.FormatDuration(r.leaveTs - r.joinTs))
        end
        lines[#lines + 1] = "Click to open the Bad Guys tab."
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("watchlist") end,
})

CC:RegisterTile({
    id = "FurysGuildToolset.autoReview",
    addon = ADDON,
    name = "Automatic actions to review",
    glyph = "EsoUI/Art/MainMenu/menuBar_journal_up.dds",
    essential = true,
    order = 24,
    action = { name = "Review", tip = "Opens History on the Auto category, showing only the ones you haven't reviewed." },
    count = function() return GT.AutoLog:CountNew(), "warn" end,
    line = function()
        local n = GT.AutoLog:CountNew()
        if n == 0 then return "No automatic actions to review" end
        local newest = GT.AutoLog:NewestNewText() or ""
        if n == 1 then return "1 automatic action to review: " .. newest end
        return string.format("%d automatic actions to review, newest: %s", n, newest)
    end,
    tip = "Things Guild Toolset did on its own (auto-demotes, demotions it skipped, the auto-demote limit) that you haven't reviewed yet. Click to see them in History, Category: Auto. Right-click a row there and pick Mark reviewed.",
    open = function() GT.AutoLog:ShowNew() end,
})

------------------------------------------------------------------------------
-- 2026.12.11.03 (Albert): guild banks, the same lines as the top of the Bank tab: how full each
-- bank is, stacks taken today and put back, the last restack. Starts turned off (not essential).
-- The count is how many banks are nearly full.
------------------------------------------------------------------------------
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
    name = "Guild banks",
    glyph = "EsoUI/Art/Icons/servicemappins/servicepin_bank.dds",
    order = 35,
    action = { name = "Open", tip = "Opens the Bank tab." },
    count = function() return #NearlyFull(), "warn" end,
    line = function()
        local bank = Bank()
        local lines = bank.sv and bank:GuildLines() or {}
        if #lines == 0 then return "Bank space, bank alerts and restack are turned off" end
        local full = NearlyFull()
        if #full == 0 then return "No guild bank is nearly full" end
        local names = {}
        for _, guildId in ipairs(full) do names[#names + 1] = U.GuildName(guildId) end
        return string.format("%d guild %s nearly full (%s)", #full, Plural(#full, "bank", "banks"), table.concat(names, ", "))
    end,
    tip = function()
        local bank = Bank()
        local lines = bank.sv and bank:GuildLines() or {}
        if #lines == 0 then return "Each guild bank: how full it is, stacks taken today and put back, and the last restack. Turn on Bank space, Bank alerts or Guild bank restack in Guild Toolset settings." end
        lines[#lines + 1] = "Click to open the Bank tab."
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("bank") end,
})

------------------------------------------------------------------------------
-- 1.34.36 tiles. All start turned off (not essential). Each one only counts while its feature
-- is turned on in this addon; otherwise its card line says the feature is off.
------------------------------------------------------------------------------
local KEEP_S = 60   -- roster and blacklist reads take some work, so they are kept for a minute

-- A value worked out at most once a minute. Reset(key) makes the next call work it out again.
local kept = {}
local function Kept(key, build)
    local now = GetTimeStamp()
    local entry = kept[key]
    if not entry or now - entry.at >= KEEP_S then
        entry = { at = now, value = build() }
        kept[key] = entry
    end
    return entry.value
end
local function Reset(key) kept[key] = nil end

-- Up to `most` lines of a list, then "...and N more".
local function Lines(lines, list, most, fn)
    for i, item in ipairs(list) do
        if i > most then lines[#lines + 1] = string.format("...and %d more", #list - most); break end
        lines[#lines + 1] = fn(item)
    end
end

------------------------------------------------------------------------------
-- Inactive members: offline longer than the limit for their rank (Members > Inactive tab)
------------------------------------------------------------------------------
local function Members() return GT.modules.members end

local function Inactive()
    local members = Members()
    if not (members.sv and members:AnyInactiveOn()) then return nil, {} end
    return Kept("inactive", function()
        local list, counts = members:BuildInactive(), {}
        for _, m in ipairs(list) do counts[m.guildId] = (counts[m.guildId] or 0) + 1 end
        return { list = list, counts = counts }
    end)
end

CC:RegisterTile({
    id = "FurysGuildToolset.inactive",
    addon = ADDON,
    name = "Inactive members",
    glyph = "EsoUI/Art/Guild/tabIcon_roster_up.dds",
    order = 40,
    count = function()
        local found = Inactive()
        return found and #found.list or 0, "warn"
    end,
    line = function()
        local found = Inactive()
        if not found then return "Inactivity alerts are turned off" end
        local n = #found.list
        if n == 0 then return "Nobody is past your inactive limits" end
        return string.format("%d inactive %s (%s)", n, Plural(n, "member", "members"), PerGuild(found.counts))
    end,
    tip = function()
        local found = Inactive()
        if not found then return "Members offline longer than the limit for their rank. Turn on Inactivity alerts in Guild Toolset settings > Guild rules." end
        if #found.list == 0 then return "Members offline longer than the limit for their rank. None right now." end
        local lines = { "Offline longer than the limit for their rank:" }
        Lines(lines, found.list, 8, function(m)
            return string.format("%s (%s): %d days, limit %d", m.name, U.GuildName(m.guildId), math.floor(m.offlineSecs / 86400), m.limitDays or 0)
        end)
        lines[#lines + 1] = "Click to open the Inactive tab. Counted again once a minute."
        return table.concat(lines, "\n")
    end,
    open = function()
        Reset("inactive")
        GT.Report:Show("inactive")
    end,
})

------------------------------------------------------------------------------
-- Watched player joined: someone on your watchlist, or on another of your guilds' blacklists,
-- who joined one of your guilds recently and is still in it (the joins Hopper Watch keeps)
------------------------------------------------------------------------------
local function Hoppers() return GT.modules.hoppers end

local function WatchedJoins()
    local hoppers = Hoppers()
    if not (hoppers.sv and hoppers.sv.enabled) then return nil end
    return Kept("watched", function()
        local list = {}
        local blacklists = hoppers:GetBlacklists()   -- read once for every join below
        for guildId, joins in pairs(hoppers.sv.joins) do
            if U.IsPlayerInGuild(guildId) and GT:IsAlertGuild(guildId) and hoppers:G(guildId).alertOnWatchlistJoin then
                for name, ts in pairs(joins) do
                    if U.IsMember(guildId, name) then
                        local watch = hoppers:GetWatch(name)
                        local why = watch and watch.reason
                        if not watch then
                            local person = blacklists[zo_strlower(name)]
                            for _, ban in ipairs(person and person.bans or {}) do
                                if ban.guildId ~= guildId then
                                    why = string.format("on the %s blacklist", U.GuildName(ban.guildId))
                                    break
                                end
                            end
                        end
                        if why then list[#list + 1] = { guildId = guildId, name = name, at = ts, why = why } end
                    end
                end
            end
        end
        table.sort(list, function(a, b) return a.at > b.at end)
        return list
    end)
end

-- A join shows on the tile at once, not after the next minute.
-- 2026.12.13.13 (ESOUI review): registered once this addon has loaded, not while the file loads.
EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_CCWatched", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= GT.name then return end
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_CCWatched", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_CCWatched", EVENT_GUILD_MEMBER_ADDED, function()
        Reset("watched")
        zo_callLater(function() CC:Changed("FurysGuildToolset.watched") end, 1000)
    end)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_CCWatched", EVENT_GUILD_MEMBER_REMOVED, function()
        Reset("watched")
        Reset("inactive")
    end)
end)

CC:RegisterTile({
    id = "FurysGuildToolset.watched",
    addon = ADDON,
    name = "Watched player joined",
    glyph = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds",
    order = 50,
    count = function()
        local list = WatchedJoins()
        return list and #list or 0, "bad"
    end,
    line = function()
        local list = WatchedJoins()
        if not list then return "Bank hopper report is turned off" end
        if #list == 0 then return "No watched player joined" end
        return string.format("%d watched %s joined", #list, Plural(#list, "player", "players"))
    end,
    tip = function()
        local list = WatchedJoins()
        if not list then return "Someone on your watchlist, or on another of your guilds' blacklists, joined one of your guilds. Turn on \"Enable hopper report\" in Guild Toolset settings > Bank hoppers and watchlist, and \"Alert when a watched or blacklisted person joins\" in Rules for each guild." end
        if #list == 0 then return "Someone on your watchlist, or on another of your guilds' blacklists, joined one of your guilds and is still in it. Nobody right now." end
        local lines = { "Joined recently and still in the guild:" }
        Lines(lines, list, 8, function(w)
            return string.format("%s joined %s %s ago: %s", w.name, U.GuildName(w.guildId), ZO_FormatTimeLargestTwo(GetTimeStamp() - w.at, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL), w.why)
        end)
        lines[#lines + 1] = "Click to open the Bad Guys tab. It clears when they leave, or after your hopper time limit."
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("watchlist") end,
})

------------------------------------------------------------------------------
-- Raffle: raffles selling or waiting for the draw. Green while selling, yellow in the last hours
-- (Raffle settings > Ending soon), red once sales have ended and the winners aren't drawn.
------------------------------------------------------------------------------
local Raffle = GT.Raffle
local LEVEL_RANK = { good = 1, warn = 2, bad = 3 }

-- { { r =, level =, text = } } for every raffle selling or waiting for its draw, and the worst level.
local function Raffles()
    if not (Raffle.sv and Raffle.sv.enabled) then return nil end
    local list, worst = {}, nil
    local now = GetTimeStamp()
    for _, r in ipairs(Raffle.sv.raffles) do
        local status = Raffle:Status(r)
        local level
        if status == "closed" then
            level = "bad"
        elseif status == "selling" then
            level = Raffle:EndingSoon(r) and "warn" or "good"
        end
        if level then
            local when = status == "closed" and "sales ended, draw the winners"
                or string.format("ends in %s", Raffle.NiceLeft(Raffle:EndTime(r) - now))
            list[#list + 1] = { r = r, level = level, text = string.format("%s: %s", Raffle:Name(r), when) }
            if not worst or LEVEL_RANK[level] > LEVEL_RANK[worst] then worst = level end
        end
    end
    return list, worst
end

CC:RegisterTile({
    id = "FurysGuildToolset.raffle",
    addon = ADDON,
    name = "Raffle",
    glyph = "EsoUI/Art/Vendor/vendor_tabIcon_sell_up.dds",
    order = 60,
    -- 1.34.62: the button on the Command Center's Bridge says "Draw" once sales have ended
    action = {
        name = function()
            local _, worst = Raffles()
            return worst == "bad" and "Draw" or "Open"
        end,
        tip = "Opens the most urgent raffle: the one waiting for its draw, else the one ending first.",
    },
    count = function()
        local list, worst = Raffles()
        return list and #list or 0, worst
    end,
    line = function()
        local list = Raffles()
        if not list then return "The raffle is turned off" end
        if #list == 0 then return "No raffle selling" end
        if #list == 1 then return list[1].text end
        return string.format("%d raffles: %s", #list, list[1].text)
    end,
    tip = function()
        local list = Raffles()
        if not list then return "Raffles selling tickets or waiting for their draw. Turn it on in Guild Toolset - Raffle settings." end
        if #list == 0 then return "Raffles selling tickets or waiting for their draw. None right now." end
        local lines = {}
        for _, item in ipairs(list) do
            lines[#lines + 1] = item.text
            lines[#lines + 1] = "   " .. Raffle:TotalsText(item.r)
        end
        lines[#lines + 1] = string.format("Green: selling. Yellow: ends within %d hours. Red: draw the winners.", Raffle.sv.soonHours or 12)
        lines[#lines + 1] = "Click to open the Raffle tab. Shift+click to pick a raffle."
        return table.concat(lines, "\n")
    end,
    open = function()
        local list = Raffles()
        if list and #list > 0 then
            -- the most urgent one
            local best = list[1]
            for _, item in ipairs(list) do
                if LEVEL_RANK[item.level] > LEVEL_RANK[best.level] then best = item end
            end
            Raffle:Show(best.r)
        else
            GT.Report:Show("raffle")
        end
    end,
    menu = function()
        local items = {}
        for _, item in ipairs(Raffles() or {}) do
            local r = item.r
            items[#items + 1] = { "Raffle: " .. item.text, function() Raffle:Show(r) end }
        end
        return items
    end,
})

------------------------------------------------------------------------------
-- Anniversaries waiting: members who reached a milestone and haven't been congratulated yet
------------------------------------------------------------------------------
local Milestones = GT.Milestones

local function Waiting()
    if not (Milestones.sv and Milestones.sv.enabled) then return nil end
    return Milestones:WaitingList()
end

local function DaysText(days)
    if days % 365 == 0 then
        local years = days / 365
        return years == 1 and "1 year" or (years .. " years")
    end
    return days .. " days"
end

CC:RegisterTile({
    id = "FurysGuildToolset.anniversaries",
    addon = ADDON,
    name = "Anniversaries waiting",
    glyph = "EsoUI/Art/Journal/journal_tabIcon_achievements_up.dds",
    order = 70,
    action = { name = "Open list", tip = "Opens the Guild Toolset Members tab with the anniversaries list showing. Pick one there to put it in the guild's chat box." },
    -- 2026.12.11.13 (Albert): while someone on the list is online, the tile is "To do" instead of
    -- good news (yellow, counted on the strip), its line says how many are online, and its strip
    -- icon glows softly (Command Center 2026.12.11.04 and later; older ones skip glow).
    count = function()
        local list = Waiting()
        if not list then return 0, "good" end
        return #list, Milestones:OnlineCount(list) > 0 and "warn" or "good"
    end,
    glow = function()
        local list = Waiting()
        return list ~= nil and #list > 0 and Milestones:OnlineCount(list) > 0
    end,
    line = function()
        local list = Waiting()
        if not list then return "Member anniversaries are turned off" end
        if #list == 0 then return "No anniversary waiting" end
        local text = string.format("%d %s to congratulate", #list, Plural(#list, "anniversary", "anniversaries"))
        local online = Milestones:OnlineCount(list)
        if online > 0 then text = string.format("%s, %d online now", text, online) end
        return text
    end,
    tip = function()
        local list = Waiting()
        if not list then return "Members who reached a milestone in the guild. Turn them on in Guild Toolset settings > Member anniversaries." end
        if #list == 0 then return "Members who reached a milestone in the guild, waiting for your congratulations. None right now." end
        local lines = { "Waiting for your congratulations:" }
        Lines(lines, list, 8, function(w)
            return string.format("%s: %s in %s%s", w.name, DaysText(w.days), U.GuildName(w.guildId),
                Milestones:IsOnline(w) and " (online now)" or "")
        end)
        lines[#lines + 1] = "Click to open the list on the Members tab. A name stays until your line shows in guild chat."
        return table.concat(lines, "\n")
    end,
    -- 2026.12.10.04 (Albert): the tile only opens the list; it never fills chat by itself.
    open = function()
        local list = Waiting()
        if list and #list > 0 then
            Milestones:ShowList()
        else
            GT.Report:Show("members")
        end
    end,
})

-- The tile's count follows the list when your guild chat line takes a name off.
Milestones.onChanged = function() CC:Changed("FurysGuildToolset.anniversaries") end

------------------------------------------------------------------------------
-- 1.34.38: trader sales this week (and today, since midnight on your PC's clock), per guild,
-- from the Trader week totals. Green: it never asks for attention.
------------------------------------------------------------------------------
local function Trader() return GT.modules.trader end

-- { { guildId, w, today, todayTax, read } } for every guild with sales this week, most first.
local function SalesList()
    local tw = Trader()
    if not (tw.sv and tw.sv.enabled) then return nil end
    local start = tw:CurrentWeekStart()
    local list = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local w = tw:GetWeek(guildId, start)
        local today, todayTax, read = tw:Today(guildId)
        -- 1.34.40: only the guilds ticked in Guild Toolset's guild settings, like every alert
        if GT:IsAlertGuild(guildId) and ((w and w.sales > 0) or today > 0) then
            list[#list + 1] = { guildId = guildId, sales = w and w.sales or 0, tax = w and w.tax or 0, value = w and w.value or 0,
                today = today, todayTax = todayTax, read = read }
        end
    end
    table.sort(list, function(a, b) return a.sales > b.sales end)
    return list, start
end

CC:RegisterTile({
    id = "FurysGuildToolset.sales",
    addon = ADDON,
    name = "Trader sales this week",
    glyph = "EsoUI/Art/Currency/currency_gold.dds",
    order = 80,
    count = function()
        local list = SalesList()
        local total = 0
        for _, e in ipairs(list or {}) do total = total + e.sales end
        return total, "good"
    end,
    line = function()
        local list = SalesList()
        if not list then return "Trader and sales are turned off" end
        if #list == 0 then return "No trader sales yet this week" end
        local parts = {}
        for _, e in ipairs(list) do
            parts[#parts + 1] = string.format("%s %d (today %d)", U.GuildName(e.guildId), e.sales, e.today)
        end
        return "Sales this week: " .. table.concat(parts, ", ")
    end,
    tip = function()
        local list, start = SalesList()
        if not list then return "Sales at your guilds' traders this trader week and today. Turn them on in Guild Toolset settings > Trader and sales." end
        if not GT:AnyAlertGuild() then return "Sales at your guilds' traders this trader week and today. No guild is ticked in Guild Toolset's guild settings." end
        local lines = { string.format("Sales at your guilds' traders since the trader change (%s), from guild history:", os.date("%a %b %d %H:%M", start)) }
        if #list == 0 then lines[#lines + 1] = "No sales read yet this week." end
        Lines(lines, list, 8, function(e)
            return string.format("%s: %d %s this week, %s sales tax (%s sold). Today (since midnight): %d, %s%s", U.GuildName(e.guildId),
                e.sales, Plural(e.sales, "sale", "sales"), U.FormatGold(e.tax), U.FormatGold(e.value), e.today, U.FormatGold(e.todayTax),
                e.read == true and "" or e.read == "failed" and " (couldn't read today's history)" or " (still reading)")
        end)
        if not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_TRADER, nil, "weekly") then
            lines[#lines + 1] = "Guild history is still loading, so these may go up."
        end
        lines[#lines + 1] = "Click to open the Trader tab."
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("trader") end,
})

------------------------------------------------------------------------------
-- 1.34.62: "Coming up" on the Command Center's Bridge tab: the event you have sign-ups for, and
-- when each raffle starts or ends. Asked only while the Bridge is on screen. An older Command
-- Center has no "Coming up" list, so nothing is handed over.
------------------------------------------------------------------------------
if CC.RegisterTimeline then
    local Events = GT.Events

    CC:RegisterTimeline({
        id = "FurysGuildToolset.times",
        addon = ADDON,
        list = function()
            local items = {}
            local now = GetTimeStamp()
            local sv = Events.sv
            if sv and sv.enabled and sv.event and sv.event.time then
                local ev = sv.event
                local start = Events.StartTime(ev.time, now)
                if start then
                    items[#items + 1] = { at = start, text = "Guild event: " .. ev.title, sub = ev.time,
                                          open = function() GT.Report:Show("events") end }
                end
            end
            if Raffle.sv and Raffle.sv.enabled then
                for _, r in ipairs(Raffle.sv.raffles) do
                    local status = Raffle:Status(r)
                    local at, words
                    if status == "selling" then
                        at, words = Raffle:EndTime(r), "Raffle ends: "
                    elseif status == "scheduled" then
                        at, words = Raffle:StartTime(r), "Raffle starts: "
                    end
                    if at then
                        items[#items + 1] = { at = at, text = words .. Raffle:Name(r), open = function() Raffle:Show(r) end }
                    end
                end
            end
            return items
        end,
    })
end

-- 2026.12.13.21: the Auto invite tile (ON / FULL / OFF). LibFury registers it once, for whichever
-- Fury addon that shows Auto invite asks first (this one or Fury's Quality of Life).
LibFury.Invite:Tile(CC, ADDON)
