-- This addon's tiles for Fury's Command Center that hold a list, its "Coming up" lines and its part of
-- the ready check. See CommandCenter.lua.

local GT = FurysGuildToolset
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local U = GT.Util
local ADDON = GT.Theme.MENU_NAME
local I = GT.ccInner
local PerGuild, Plural = I.PerGuild, I.Plural

-- Tiles. All start turned off (not essential). Each one only counts while its feature is turned on in
-- this addon; otherwise its card line says the feature is off.
local KEEP_S = 300
local kept = {}
local function Kept(key, build)
    local now = GetTimeStamp()
    local entry = kept[key]
    if not entry then
        entry = { at = now, value = build() }
        kept[key] = entry
    elseif now - entry.at >= KEEP_S and not entry.pending then
        entry.pending = true
        zo_callLater(function()
            if kept[key] == entry then kept[key] = { at = GetTimeStamp(), value = build() } end
        end, 100)
    end
    return entry.value
end

local function Reset(key) kept[key] = nil end

-- Up to `most` lines of a list, then "...and N more".
local function Lines(lines, list, most, fn)
    for i, item in ipairs(list) do
        if i > most then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_2), #list - most)
            break
        end
        lines[#lines + 1] = fn(item)
    end
end

-- Inactive members: offline longer than the limit for their rank (Members > Inactive tab)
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
    name = GetString(SI_FURYSGUILDTOOLSET_INACTIVE_MEMBERS),
    glyph = "EsoUI/Art/Guild/tabIcon_roster_up.dds",
    order = 40,
    count = function()
        local found = Inactive()
        return found and #found.list or 0, "warn"
    end,
    line = function()
        local found = Inactive()
        if not found then return GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_ALERTS_ARE_TURNED_OFF) end
        local n = #found.list
        if n == 0 then return GetString(SI_FURYSGUILDTOOLSET_NOBODY_IS_PAST_YOUR_INACTIVE_LIMITS) end
        return string.format(GetString(Plural(n, SI_FURYSGUILDTOOLSET_INACTIVE_1_MEMBER, SI_FURYSGUILDTOOLSET_INACTIVE_N_MEMBERS)), n,
            PerGuild(found.counts))
    end,
    tip = function()
        local found = Inactive()
        if not found then return GetString(SI_FURYSGUILDTOOLSET_MEMBERS_OFFLINE_LONGER_THAN_THE_LIMIT) end
        if #found.list == 0 then
            return GetString(SI_FURYSGUILDTOOLSET_MEMBERS_OFFLINE_LONGER_THAN_THE_LIMIT_2)
        end
        local lines = { GetString(SI_FURYSGUILDTOOLSET_OFFLINE_LONGER_THAN_THE_LIMIT_FOR) }
        Lines(lines, found.list, 8, function(m)
            return string.format(GetString(SI_FURYSGUILDTOOLSET_DAYS_LIMIT), m.name, U.GuildName(m.guildId),
                math.floor(m.offlineSecs / 86400), m.limitDays or 0)
        end)
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_INACTIVE_TAB)
        return table.concat(lines, "\n")
    end,
    open = function()
        Reset("inactive")
        GT.Report:Show("inactive")
    end,
})

-- Watched player joined: someone on your watchlist, or on another of your guilds' blacklists,
-- who joined one of your guilds recently and is still in it (the joins Hopper Watch keeps)
local function Hoppers() return GT.modules.hoppers end

-- "On the blacklist of <guild>" for someone blacklisted in another of your guilds, or nil.
local function OtherBlacklist(blacklists, name, guildId)
    local person = blacklists[zo_strlower(name)]
    for _, ban in ipairs(person and person.bans or {}) do
        if ban.guildId ~= guildId then
            return string.format(GetString(SI_FURYSGUILDTOOLSET_ON_THE_BLACKLIST), U.GuildName(ban.guildId))
        end
    end
    return nil
end

local function WatchedJoins()
    local hoppers = Hoppers()
    if not (hoppers.sv and hoppers.sv.enabled) then return nil end
    return Kept("watched", function()
        local list = {}
        local blacklists = hoppers:GetBlacklists()   -- read once for every join below
        for guildId, joins in pairs(hoppers.sv.joins) do
            local on = U.IsPlayerInGuild(guildId) and GT:IsAlertGuild(guildId) and hoppers:G(guildId).alertOnWatchlistJoin
            for name, ts in pairs(on and joins or {}) do
                local member = U.IsMember(guildId, name)
                local watch = member and hoppers:GetWatch(name)
                local why = watch and watch.reason or member and not watch and OtherBlacklist(blacklists, name, guildId)
                if why then list[#list + 1] = { guildId = guildId, name = name, at = ts, why = why } end
            end
        end
        table.sort(list, function(a, b) return a.at > b.at end)
        return list
    end)
end

-- A join shows on the tile at once, not after the next minute. Registered once this addon has loaded,
-- not while the file loads.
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
    name = GetString(SI_FURYSGUILDTOOLSET_WATCHED_PLAYER_JOINED),
    glyph = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds",
    order = 50,
    count = function()
        local list = WatchedJoins()
        return list and #list or 0, "bad"
    end,
    line = function()
        local list = WatchedJoins()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPER_REPORT_IS_TURNED_OFF) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_WATCHED_PLAYER_JOINED) end
        return string.format(GetString(Plural(#list, SI_FURYSGUILDTOOLSET_WATCHED_JOINED_1_PLAYER,
                SI_FURYSGUILDTOOLSET_WATCHED_JOINED_N_PLAYERS)),
            #list)
    end,
    tip = function()
        local list = WatchedJoins()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_SOMEONE_ON_YOUR_WATCHLIST_OR_ON) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_SOMEONE_ON_YOUR_WATCHLIST_OR_ON_2) end
        local lines = { GetString(SI_FURYSGUILDTOOLSET_JOINED_RECENTLY_AND_STILL_IN_THE) }
        Lines(lines, list, 8, function(w)
            return string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_AGO), w.name, U.GuildName(w.guildId),
                ZO_FormatTimeLargestTwo(GetTimeStamp() - w.at, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL), w.why)
        end)
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BAD_GUYS_2)
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("watchlist") end,
})

-- Raffle: raffles selling or waiting for the draw. Green while selling, yellow in the last hours
-- (Raffle settings > Ending soon), red once sales have ended and the winners aren't drawn.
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
            local when = status == "closed" and (GetString(SI_FURYSGUILDTOOLSET_SALES_ENDED_DRAW_THE_WINNERS))
                or string.format(GetString(SI_FURYSGUILDTOOLSET_ENDS_IN_2), Raffle.NiceLeft(Raffle:EndTime(r) - now))
            list[#list + 1] = { r = r, level = level, text = string.format("%s: %s", Raffle:Name(r), when) }
            if not worst or LEVEL_RANK[level] > LEVEL_RANK[worst] then worst = level end
        end
    end
    return list, worst
end

CC:RegisterTile({
    id = "FurysGuildToolset.raffle",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2),
    glyph = "EsoUI/Art/Vendor/vendor_tabIcon_sell_up.dds",
    order = 60,
    -- The button on the Command Center's Bridge says "Draw" once sales have ended
    action = {
        name = function()
            local _, worst = Raffles()
            return worst == "bad" and (GetString(SI_FURYSGUILDTOOLSET_DRAW)) or GetString(SI_LIBFURY_W_OPEN)
        end,
        tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_MOST_URGENT_RAFFLE_THE),
    },
    count = function()
        local list, worst = Raffles()
        return list and #list or 0, worst
    end,
    line = function()
        local list = Raffles()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE_IS_TURNED_OFF) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_RAFFLE_SELLING) end
        if #list == 1 then return list[1].text end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLES_2), #list, list[1].text)
    end,
    tip = function()
        local list = Raffles()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_RAFFLES_SELLING_TICKETS_OR_WAITING_FOR) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_RAFFLES_SELLING_TICKETS_OR_WAITING_FOR_2) end
        local lines = {}
        for _, item in ipairs(list) do
            lines[#lines + 1] = item.text
            lines[#lines + 1] = "   " .. Raffle:TotalsText(item.r)
        end
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GREEN_SELLING_YELLOW_ENDS_WITHIN_HOURS), Raffle.sv.soonHours or 12)
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_RAFFLE_TAB)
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
            items[#items + 1] = { string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_TEXT), item.text), function() Raffle:Show(r) end }
        end
        return items
    end,
})

-- Anniversaries waiting: members who reached a milestone and haven't been congratulated yet
local Milestones = GT.Milestones

local function Waiting()
    if not (Milestones.sv and Milestones.sv.enabled) then return nil end
    return Milestones:WaitingList()
end

local function DaysText(days)
    if days % 365 == 0 then
        local years = days / 365
        return years == 1 and (GetString(SI_FURYSGUILDTOOLSET_N1_YEAR)) or string.format(GetString(SI_FURYSGUILDTOOLSET_N_YEARS), years)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_N_DAYS), days)
end

CC:RegisterTile({
    id = "FurysGuildToolset.anniversaries",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_ANNIVERSARIES_WAITING),
    glyph = "EsoUI/Art/Journal/journal_tabIcon_achievements_up.dds",
    order = 70,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_OPEN_LIST),
        tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_TOOLSET_MEMBERS_TAB) },
    -- While someone on the list is online, the tile is "To do" instead of good news (yellow, counted
    -- on the strip), its line says how many are online, and its strip icon glows softly (Command
    -- Center and later, older ones skip glow).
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
        if not list then return GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES_ARE_TURNED_OFF) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_ANNIVERSARY_WAITING) end
        local text = string.format(GetString(Plural(#list, SI_FURYSGUILDTOOLSET_TO_CONGRATULATE_1_ANNIVERSARY,
                SI_FURYSGUILDTOOLSET_TO_CONGRATULATE_N_ANNIVERSARIES)),
            #list)
        local online = Milestones:OnlineCount(list)
        if online > 0 then
            text = string.format(GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW_3), text, online)
        end
        return text
    end,
    tip = function()
        local list = Waiting()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_REACHED_A_MILESTONE_IN_2) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_REACHED_A_MILESTONE_IN_3) end
        local lines = { GetString(SI_FURYSGUILDTOOLSET_WAITING_FOR_YOUR_CONGRATULATIONS) }
        Lines(lines, list, 8, function(w)
            return string.format(GetString(SI_FURYSGUILDTOOLSET_IN_7), w.name, DaysText(w.days), U.GuildName(w.guildId),
                Milestones:IsOnline(w) and (GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW_4)) or "")
        end)
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_LIST_ON)
        return table.concat(lines, "\n")
    end,
    -- The tile only opens the list; it never fills chat by itself.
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

-- Trader sales this week (and today, since midnight on your PC's clock), per guild, from the Trader
-- week totals. Green: it never asks for attention.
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
        -- Only the guilds ticked in Guild Toolset's guild settings, like every alert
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
    name = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_THIS_WEEK),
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
        if not list then return GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES_ARE_TURNED_OFF) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_NO_TRADER_SALES_YET_THIS_WEEK) end
        local parts = {}
        for _, e in ipairs(list) do
            parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TODAY_2), U.GuildName(e.guildId), e.sales, e.today)
        end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_THIS_WEEK_LIST), table.concat(parts, ", "))
    end,
    tip = function()
        local list, start = SalesList()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_SALES_AT_YOUR_GUILDS_TRADERS_THIS) end
        if not GT:AnyAlertGuild() then
            return GetString(SI_FURYSGUILDTOOLSET_SALES_AT_YOUR_GUILDS_TRADERS_THIS_2)
        end
        local lines = { string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_AT_YOUR_GUILDS_TRADERS_SINCE),
            GT.Theme.OsDate("%a %b %d ", start) .. GT.Theme.Time(start)) }
        if #list == 0 then lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_SALES_READ_YET_THIS_WEEK) end
        Lines(lines, list, 8, function(e)
            return string.format(GetString(Plural(e.sales, SI_FURYSGUILDTOOLSET_THIS_WEEK_SALES_TAX_SOLD_TODAY_1_SALE,
                    SI_FURYSGUILDTOOLSET_THIS_WEEK_SALES_TAX_SOLD_TODAY_N_SALES)),
                U.GuildName(e.guildId),
                e.sales, U.FormatGold(e.tax), U.FormatGold(e.value), e.today, U.FormatGold(e.todayTax),
                e.read == true and "" or e.read == "failed" and (GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_TODAY_S_HISTORY))
                    or GetString(SI_FURYSGUILDTOOLSET_STILL_READING))
        end)
        if not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_TRADER, nil, "weekly") then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_GUILD_HISTORY_IS_STILL_LOADING_SO)
        end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_TRADER_TAB)
        return table.concat(lines, "\n")
    end,
    open = function() GT.Report:Show("trader") end,
})

-- "Coming up" on the Command Center's Bridge tab: the event you have sign-ups for, and when each
-- raffle starts or ends. Asked only while the Bridge is on screen. An older Command Center has no
-- "Coming up" list, so nothing is handed over.
local BID_WINDOW = 24 * 3600

-- { { guildId, missing, planned } } for each guild with planned bids not in, and the seconds left.
local function MissingBids()
    local TB = GT.TraderBids
    if not TB.started then return nil end
    local left = TB:Deadline() - GetTimeStamp()
    if left <= 0 or left > BID_WINDOW then return nil end
    local list = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local planned = TB.CanBid(guildId) and #TB:Plan(guildId) > 0
        local has = planned and TB:GetBids(guildId)
        local _, totals
        if has then
            _, totals = TB:Compare(guildId)
        end
        if totals and totals.missing > 0 then
            list[#list + 1] = { guildId = guildId, missing = totals.missing, planned = totals.planned }
        end
        if planned and not has and not TB:IsAsking(guildId) then TB:AskBids(guildId) end
    end
    return list, left
end

CC:RegisterTile({
    id = "FurysGuildToolset.bidsMissing",
    addon = ADDON,
    name = GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_NAME),
    glyph = "EsoUI/Art/Guild/tabIcon_heraldry_up.dds",
    essential = true,
    order = 32,
    action = { name = GetString(SI_FURYSGUILDTOOLSET_REVIEW), tip = GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_ACTION_TIP) },
    count = function()
        local list = MissingBids()
        local n = 0
        for _, e in ipairs(list or {}) do n = n + e.missing end
        return n, "warn"
    end,
    line = function()
        local list, left = MissingBids()
        if not list then return GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_NOT_NOW) end
        if #list == 0 then return GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_ALL_IN) end
        local parts = {}
        for _, e in ipairs(list) do
            parts[#parts + 1] = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_GUILD), U.GuildName(e.guildId), e.missing, e.planned)
        end
        return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_LINE), table.concat(parts, ", "), U.FormatDuration(left))
    end,
    tip = GetString(SI_FURYSGUILDTOOLSET_CC_BIDS_TIP),
    open = function() GT.Report:Show("trader") end,
})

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
                    items[#items + 1] = { at = start, text = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_EVENT_TITLE),
                        Events.ShownName(ev.title)),
                        sub = Events.DateTime(start),
                                          open = function() GT.Report:Show("events") end }
                end
            end
            if Raffle.sv and Raffle.sv.enabled then
                for _, r in ipairs(Raffle.sv.raffles) do
                    local status = Raffle:Status(r)
                    local at, words
                    if status == "selling" then
                        at, words = Raffle:EndTime(r), SI_FURYSGUILDTOOLSET_RAFFLE_ENDS_NAME
                    elseif status == "scheduled" then
                        at, words = Raffle:StartTime(r), SI_FURYSGUILDTOOLSET_RAFFLE_STARTS_NAME
                    end
                    if at then
                        items[#items + 1] = { at = at, text = string.format(GetString(words), Raffle:Name(r)),
                            open = function() Raffle:Show(r) end }
                    end
                end
            end
            return items
        end,
    })
end

-- "Before the pull" (the role toolsets' tile) says when your group role is not the role you signed up
-- as on the pasted event, from four hours before its start to four hours after. The sign-up role is
-- looked up at most once in 30 seconds.
if LibFury.Ready and LibFury.Ready.Add then
    local ROLE_OF_KIND = { tank = LFG_ROLE_TANK, heal = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }
    local SPAN = 4 * 60 * 60
    local seen = { at = -100 }
    local function SignedAs()
        local Events = GT.Events
        local sv = Events.sv
        if not (sv and sv.enabled and sv.event and sv.event.time) then return nil end
        local now = GetTimeStamp()
        local start = Events.StartTime(sv.event.time, now)
        if not start or math.abs(now - start) > SPAN then return nil end
        local state = Events:State()
        local me = zo_strlower(GetDisplayName())
        for _, info in ipairs(state and state.entries or {}) do
            local want = ROLE_OF_KIND[info.section.kind]
            if want and info.account and zo_strlower(info.account) == me then return want, sv.event.title end
        end
        return nil
    end
    LibFury.Ready:Add("FurysGuildToolset.signup", function()
        local now = GetFrameTimeSeconds()
        if now - seen.at > 30 then
            seen.at = now
            seen.role, seen.title = SignedAs()
        end
        if not seen.role or GetGroupMemberSelectedRole("player") == seen.role then return nil end
        return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_READY_SIGNED_AS), zo_strformat("<<1>>", GetString("SI_LFGROLE", seen.role)),
            tostring(GT.Events.ShownName(seen.title)))
    end)
end

-- The Auto invite tile (ON / FULL / OFF). LibFury registers it once, for whichever Fury addon that
-- shows Auto invite asks first (this one or Fury's Quality of Life).
LibFury.Invite:Tile(CC, ADDON)
