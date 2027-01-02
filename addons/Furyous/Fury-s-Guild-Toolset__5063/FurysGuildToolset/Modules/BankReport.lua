-- Bank report: everything one member did at one guild bank, for the fallout after a guild bank
-- robbery.

local GT = FurysGuildToolset
local U = GT.Util

local BR = {}
BR.inner = {}   -- what the two Bank report files share
local I = BR.inner

GT.BankReport = BR
local DISCORD_MAX = 1900      -- Discord allows 2,000 characters in one message; leave room

local ITEM_TYPES = { item_out = true, item_in = true }
local BANK_TYPES = { item_out = true, item_in = true, gold_out = true, gold_in = true }

local WHAT = {
    item_out = GetString(SI_FURYSGUILDTOOLSET_ITEM_TAKEN), item_in = GetString(SI_FURYSGUILDTOOLSET_ITEM_DEPOSITED),
        gold_out = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN), gold_in = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED),
    join = GetString(SI_FURYSGUILDTOOLSET_JOINED), app_ok = GetString(SI_FURYSGUILDTOOLSET_APPLICATION_ACCEPTED),
        invite = GetString(SI_FURYSGUILDTOOLSET_INVITED), leave = GetString(SI_FURYSGUILDTOOLSET_LEFT_2),
        kick = GetString(SI_FURYSGUILDTOOLSET_KICKED),
    promote = GetString(SI_FURYSGUILDTOOLSET_PROMOTED), demote = GetString(SI_FURYSGUILDTOOLSET_DEMOTED),
        bl_add = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED), bl_remove = GetString(SI_FURYSGUILDTOOLSET_OFF_THE_BLACKLIST),
}

local COVERS = {
    { id = "joined", label = GetString(SI_FURYSGUILDTOOLSET_SINCE_THEY_JOINED) },
    { id = "7", label = GetString(SI_FURYSGUILDTOOLSET_LAST_7_DAYS), days = 7 },
    { id = "30", label = GetString(SI_FURYSGUILDTOOLSET_LAST_30_DAYS), days = 30 },
    { id = "90", label = GetString(SI_FURYSGUILDTOOLSET_LAST_90_DAYS), days = 90 },
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THERE_IS) },
    { id = "custom", label = GetString(SI_FURYSGUILDTOOLSET_PICK_DATES) },
}

local function T() return GT.Theme end

local function Lower(name) return zo_strlower(name or "") end

local function ItemName(link)
    if not link or link == "" then return "?" end
    local name = GetItemLinkName(link)
    if not name or name == "" then return link end
    return zo_strformat("<<t:1>>", name)
end

local function Clean(value)
    return (tostring(value or ""):gsub("[\t\n]", " "))
end

local function Num(n) return LibFury.Num(n or 0) end

-- Seconds your clock is ahead of UTC at ts (summer time included).
local function UtcOffset(ts)
    local here = os.date("*t", ts)
    local utc = os.date("!*t", ts)
    utc.isdst = here.isdst
    return os.time(here) - os.time(utc)
end

local function ZoneText(ts)
    local off = UtcOffset(ts)
    if off == 0 then return "UTC" end
    local sign = off > 0 and "+" or "-"
    off = math.abs(off)
    local h, m = math.floor(off / 3600), math.floor((off % 3600) / 60)
    if m > 0 then return string.format("UTC%s%d:%02d", sign, h, m) end
    return string.format("UTC%s%d", sign, h)
end

local function LocalStamp(ts) return os.date("%Y-%m-%d %H:%M", ts) end
local function UtcStamp(ts) return os.date("!%Y-%m-%d %H:%M", ts) end

-- Reading the member's events

local function IsTheirs(e, name)
    if BANK_TYPES[e.t] or e.t == "join" or e.t == "leave" then return Lower(e.who) == name end
    if e.t == "app_ok" or e.t == "invite" or e.t == "kick" or e.t == "promote" or e.t == "demote"
        or e.t == "bl_add" or e.t == "bl_remove" then
        return Lower(e.target) == name
    end
    return false
end

local function SortEvents(list)
    table.sort(list, function(a, b)
        if a.ts ~= b.ts then return a.ts < b.ts end
        return (a.id or 0) < (b.id or 0)
    end)
end

-- The guilds a name has events in (from a list of entries), newest bank event first.
local function GuildsOf(entries, name)
    local last, any = {}, {}
    for _, e in ipairs(entries) do
        if IsTheirs(e, name) then
            any[e.g] = math.max(any[e.g] or 0, e.ts)
            if BANK_TYPES[e.t] then last[e.g] = math.max(last[e.g] or 0, e.ts) end
        end
    end
    local list = {}
    for g in pairs(any) do list[#list + 1] = g end
    table.sort(list, function(a, b)
        local la, lb = last[a] or 0, last[b] or 0
        if la ~= lb then return la > lb end
        return any[a] > any[b]
    end)
    return list
end

local function LogModule() return GT:GetModule("log") end

local function LogOn()
    local log = LogModule()
    return log and log.sv and log.sv.enabled
end

-- Reads one guild's roster, bank item and bank gold history from LibHistoire (the History log is
-- off). Rows come in as LibHistoire hands them over; done() runs once all three are read.
function BR:ReadLibHistoire(guildId, done)
    local key = tostring(guildId)
    local cache = self.lhCache and self.lhCache[key]
    if cache and (cache.loading or GetTimeStamp() - cache.at < 120) then
        if not cache.loading then done() end
        return
    end
    self.lhCache = self.lhCache or {}
    cache = { loading = true, at = GetTimeStamp(), list = {}, notes = {} }
    self.lhCache[key] = cache
    if not LibHistoire:IsReady() then
        cache.loading, cache.notes[1], cache.at = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_IS_STILL_STARTING_TRY_AGAIN), 0
        done()
        return
    end
    local categories = { GUILD_HISTORY_EVENT_CATEGORY_ROSTER, GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM,
                         GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
    local left = #categories
    local function OneDone()
        left = left - 1
        if left == 0 then
            cache.loading, cache.at = false, GetTimeStamp()
            done()
        end
    end
    for _, category in ipairs(categories) do
        local processor = LibHistoire:CreateGuildHistoryProcessor(guildId, category, GT.name)
        if not processor then
            cache.notes[#cache.notes + 1] = GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_HAS_NOTHING_SAVED_FOR_THIS)
            OneDone()
        else
            local started = processor:StartIteratingTimeRange(0, GetTimeStamp() + 1, function(event)
                local e = GT.EventLog.ToEntry(guildId, category, GT.History.CopyEventInfo(event))
                if e then cache.list[#cache.list + 1] = e end
            end, function() OneDone() end)
            if not started then
                cache.notes[#cache.notes + 1] = GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_IS_BUSY_CLOSE_AND_OPEN)
                OneDone()
            end
        end
    end
end

-- Every entry the report can use: the History log's, or what LibHistoire read for this guild.
function BR:Entries(guildId)
    if LogOn() then return LogModule().entries or {} end
    local cache = self.lhCache and self.lhCache[tostring(guildId)]
    return cache and cache.list or {}
end

-- Items put back count against the oldest open takes of that item inside the time limit.
local function GiveBack(open, e, hours)
    local left = e.qty or 1
    for _, o in ipairs(open) do
        if left == 0 then break end
        local need = o.r.taken - o.r.returned
        if need > 0 and e.ts - o.ts <= hours * 3600 then
            local give = math.min(need, left)
            o.r.returned = o.r.returned + give
            left = left - give
        end
    end
end

-- Put back: each withdrawal matched with later deposits of the same item by the same member
-- within the guild's put back time (History log setting), oldest withdrawal first. The same
-- rule as the History tab and Bank alerts.
local function Returns(list, guildId)
    local log = LogModule()
    local hours = (log and log.sv) and GT:GuildSettings(log, guildId).returnHours or 72
    local groups = {}
    for _, e in ipairs(list) do
        if ITEM_TYPES[e.t] and e.link then
            local key = U.ItemKey(e.link)
            groups[key] = groups[key] or {}
            table.insert(groups[key], e)
        end
    end
    local byEntry = {}
    for _, group in pairs(groups) do
        table.sort(group, function(a, b)
            if a.ts ~= b.ts then return a.ts < b.ts end
            if a.t ~= b.t then return a.t == "item_out" end
            return (a.id or 0) < (b.id or 0)
        end)
        local open = {}
        for _, e in ipairs(group) do
            if e.t == "item_out" then
                local r = { taken = e.qty or 1, returned = 0 }
                byEntry[e] = r
                open[#open + 1] = { ts = e.ts, r = r }
            else
                GiveBack(open, e, hours)
            end
        end
    end
    return byEntry
end

-- Works out everything the window and the copies show.
-- One withdrawal added to the sums, with what came back of it.
local function AddTaken(s, e, b)
    s.stacks, s.items = s.stacks + 1, s.items + (e.qty or 1)
    if not (b and b.returned > 0) then return end
    s.itemsBack = s.itemsBack + b.returned
    if b.returned >= b.taken then s.wholeBack = s.wholeBack + 1 else s.partBack = s.partBack + 1 end
end

local function SetPeriod(self, oldest, r)
    -- The period the report covers.
    local now = GetTimeStamp()
    local covers = self.covers
    local from, to = 0, now + 1
    if covers == "joined" then
        if r.join then from = r.join.ts else covers = "all" end
    elseif covers == "custom" then
        from, to = self.from or (now - 7 * 86400), self.to or now
    else
        for _, c in ipairs(COVERS) do
            if c.id == covers and c.days then from = now - c.days * 86400 end
        end
    end
    r.covers, r.from, r.to = covers, from, to
    if covers == "joined" then
        r.coversText = string.format(GetString(SI_FURYSGUILDTOOLSET_SINCE_THEY_JOINED_TO), T().Date(from),
            T().Date(math.min(r.left and r.left.ts or now, now)))
    elseif covers == "all" then
        r.coversText = oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THERE_IS_FROM), T().Date(oldest))
            or GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THERE_IS_2)
    elseif covers == "custom" then
        r.coversText = string.format(GetString(SI_FURYSGUILDTOOLSET_TO_3), T().DateTime(from), T().DateTime(to))
    else
        for _, c in ipairs(COVERS) do if c.id == covers then r.coversText = zo_strlower(c.label) end end
    end
    return from, to
end

local function SumByItem(r, back, rows)
    -- By item: what they took, added up by item, most first. Gold on top.
    local byItem, order = {}, {}
    for _, e in ipairs(rows) do
        if e.t == "item_out" then
            local k = U.ItemKey(e.link or "")
            local it = byItem[k]
            if not it then
                it = { link = e.link, name = ItemName(e.link), stacks = 0, taken = 0, back = 0 }
                byItem[k] = it
                order[#order + 1] = it
            end
            local b = back[e]
            it.stacks, it.taken = it.stacks + 1, it.taken + (e.qty or 1)
            it.back = it.back + (b and b.returned or 0)
        end
    end
    table.sort(order, function(a, b)
        if a.taken ~= b.taken then return a.taken > b.taken end
        return a.name < b.name
    end)
    r.items = order
end

function BR:Build()
    local name, guildId = self.name, self.guildId
    local key = Lower(name)
    local mine, oldest = {}, nil
    for _, e in ipairs(self:Entries(guildId)) do
        if e.g == guildId then
            if not oldest or e.ts < oldest then oldest = e.ts end
            if IsTheirs(e, key) then mine[#mine + 1] = e end
        end
    end
    SortEvents(mine)

    local r = { name = name, guildId = guildId, guild = U.GuildName(guildId), oldest = oldest, all = mine }
    -- The last join; who invited them (the last invite before it); the last leave or kick after it.
    for _, e in ipairs(mine) do
        if e.t == "join" or e.t == "app_ok" then r.join = e end
    end
    for _, e in ipairs(mine) do
        if e.t == "invite" and (not r.join or e.ts <= r.join.ts) then r.invite = e end
        if (e.t == "leave" or e.t == "kick") and (not r.join or e.ts >= r.join.ts) then r.left = e end
        if (e.t == "promote" or e.t == "demote") and e.rank then r.rankSeen = e.rank end
    end
    if U.IsPlayerInGuild(guildId) and U.IsMember(guildId, name) then
        r.member = true
        r.rank = GetFinalGuildRankName(guildId, U.GetMemberRank(guildId, name))
    else
        r.rank = r.rankSeen
    end

    local from, to = SetPeriod(self, oldest, r)

    -- Rows in the period, with put back worked out over all their item events.
    local back = Returns(mine, guildId)
    local rows = {}
    local s = { stacks = 0, items = 0, wholeBack = 0, partBack = 0, itemsBack = 0, goldOut = 0, goldOutCount = 0,
                inStacks = 0, inItems = 0, goldIn = 0 }
    for _, e in ipairs(mine) do
        if e.ts >= from and e.ts < to then
            rows[#rows + 1] = e
            if e.t == "item_out" then
                AddTaken(s, e, back[e])
            elseif e.t == "item_in" then
                s.inStacks, s.inItems = s.inStacks + 1, s.inItems + (e.qty or 1)
            elseif e.t == "gold_out" then
                s.goldOut, s.goldOutCount = s.goldOut + (e.amount or 0), s.goldOutCount + 1
            elseif e.t == "gold_in" then
                s.goldIn = s.goldIn + (e.amount or 0)
            end
            if e.t == "item_out" or e.t == "gold_out" then
                s.first = s.first or e.ts
                s.last = e.ts
            end
        end
    end
    r.rows, r.sums, r.back = rows, s, back

    SumByItem(r, back, rows)
    return r
end

-- "not put back", "put back whole" or "put back 3 of 20" for a withdrawal.
local function BackText(r, e)
    local b = r.back[e]
    if not b or b.returned == 0 then return GetString(SI_FURYSGUILDTOOLSET_NOT_PUT_BACK), "no" end
    if b.returned >= b.taken then return GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_WHOLE), "yes" end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_OF), b.returned, b.taken), string.format("%d of %d", b.returned, b.taken)
end

-- What a row is about: the item, the gold, or the other person (invited by, kicked by).
local function Detail(e)
    if ITEM_TYPES[e.t] then return ItemName(e.link) end
    if e.t == "gold_out" or e.t == "gold_in" then return GetString(SI_LIBFURY_W_GOLD) end
    if e.t == "invite" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_BY_WHO), e.who ~= "" and e.who or "?")
    end
    if e.t == "app_ok" or e.t == "kick" or e.t == "bl_add" or e.t == "bl_remove" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_BY_WHO), (e.who and e.who ~= "") and e.who or "?")
    end
    if e.t == "promote" or e.t == "demote" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_BY), e.rank or "?", (e.who and e.who ~= "") and e.who or "?")
    end
    return ""
end

local function Count(e)
    if ITEM_TYPES[e.t] then return e.qty or 1 end
    if e.t == "gold_out" or e.t == "gold_in" then return e.amount or 0 end
    return nil
end

-- Copy texts

local function JoinText(r, stamp)
    if not r.join then
        return r.oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_GOES_BACK_TO), stamp(r.oldest))
            or GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_THERE_IS_2)
    end
    local when = stamp(r.join.ts)
    if r.join.t == "app_ok"
            and r.join.who ~= "" then return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_APPLICATION_ACCEPTED_BY), when, r.join.who)
    elseif r.invite and r.invite.who ~= "" then return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_INVITED_BY), when,
        r.invite.who) end
    return when
end

local function LeftText(r, stamp)
    if not r.left then
        return r.member and (GetString(SI_FURYSGUILDTOOLSET_STILL_A_MEMBER))
            or GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_THERE_IS_2)
    end
    if r.left.t == "kick" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_KICKED_BY), stamp(r.left.ts), (r.left.who ~= "") and r.left.who or "?")
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_LEFT_ON_THEIR_OWN), stamp(r.left.ts))
end

-- Copy report: tab-separated lines (the export window shows " | " between the columns).
function BR:ReportLines(r)
    local zone = ZoneText(GetTimeStamp())
    local function Both(ts) return LocalStamp(ts) .. " " .. zone .. " (" .. UtcStamp(ts) .. " UTC)" end
    local s = r.sums
    local lines = {
        "Guild bank report\t" .. Clean(r.name) .. "\t" .. Clean(r.guild),
        "Guild\t" .. Clean(r.guild),
        "Member\t" .. Clean(r.name) .. (r.rank and ("\trank: " .. Clean(r.rank)) or ""),
        "Joined\t" .. Clean(JoinText(r, Both)),
        "Left\t" .. Clean(LeftText(r, Both)),
        "Covers\t" .. Clean(LocalStamp(r.from > 0 and r.from or (r.oldest or 0))) .. " to "
            .. Clean(LocalStamp(math.min(r.to, GetTimeStamp()))) .. " " .. zone,
        string.format("Items taken\t%d stacks\t%d items\tput back whole: %d\tpartly: %d", s.stacks, s.items, s.wholeBack, s.partBack),
        string.format("Gold taken\t%d\t%d withdrawals", s.goldOut, s.goldOutCount),
        string.format("Deposited\t%d stacks\t%d items\t%d gold", s.inStacks, s.inItems, s.goldIn),
        "",
        string.format("Time (%s)\tTime (UTC)\tWhat\tItem or detail\tCount\tPut back", zone),
    }
    for _, e in ipairs(r.rows) do
        local _, short = "", ""
        if e.t == "item_out" then _, short = BackText(r, e) end
        local count = Count(e)
        lines[#lines + 1] = table.concat({ LocalStamp(e.ts), UtcStamp(e.ts), WHAT[e.t] or e.t, Clean(Detail(e)),
            count and tostring(count) or "", short }, "\t")
    end
    if #r.rows == 0 then lines[#lines + 1] = "Nothing in this period." end
    return lines
end

-- Copy for Discord: a few lines on top, then the items added up in a code block. Parts stay
-- under Discord's 2,000 characters; each part is a whole message.
function BR:DiscordParts(r)
    local s = r.sums
    local function Code(ts, style) return string.format("<t:%d:%s>", ts, style) end
    local head = { string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_REPORT), r.guild) }
    local who = string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBER_NAME), r.name)
    local bits = {}
    if r.join then
        bits[#bits + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_WHEN), JoinText(r, function(ts) return Code(ts, "D") end))
    end
    if r.left then
        bits[#bits + 1] = string.format(GetString(r.left.t == "kick" and SI_FURYSGUILDTOOLSET_KICKED_WHEN
            or SI_FURYSGUILDTOOLSET_LEFT_WHEN),
            Code(r.left.ts, "f"))
    end
    if #bits > 0 then who = who .. " (" .. table.concat(bits, "; ") .. ")" end
    head[#head + 1] = who
    if s.stacks > 0 or s.goldOut > 0 then
        local took = {}
        if s.stacks > 0 then
            took[#took + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_ITEMS), s.stacks, Num(s.items))
        end
        if s.goldOut > 0 then
            took[#took + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AMOUNT_GOLD), Num(s.goldOut))
        end
        local when = ""
        if s.first and s.last then
            if s.last - s.first < 86400 then
                when = string.format(GetString(SI_FURYSGUILDTOOLSET_BETWEEN_AND_ON), Code(s.first, "t"), Code(s.last, "t"),
                    Code(s.first, "D"))
            else
                when = string.format(GetString(SI_FURYSGUILDTOOLSET_BETWEEN_AND), Code(s.first, "f"), Code(s.last, "f"))
            end
        end
        local putBack = (s.wholeBack + s.partBack == 0) and (GetString(SI_FURYSGUILDTOOLSET_NOTHING))
            or string.format(GetString(SI_FURYSGUILDTOOLSET_OF_ITEMS), Num(s.itemsBack), Num(s.items))
        head[#head + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TOOK_PUT_BACK), table.concat(took, GetString(SI_LIST_AND_SEPARATOR)),
            when, putBack)
    else
        head[#head + 1] = GetString(SI_FURYSGUILDTOOLSET_TOOK_NOTHING_FROM_THE_BANK_IN)
    end
    if s.inStacks > 0 or s.goldIn > 0 then
        head[#head + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_DEPOSITED_STACKS_ITEMS_GOLD), s.inStacks, Num(s.inItems),
            Num(s.goldIn))
    end

    local rows = {}
    if s.goldOut > 0 then
        rows[#rows + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GOLD_TAB_AMOUNT), Num(s.goldOut))
    end
    for _, it in ipairs(r.items) do
        rows[#rows + 1] = Clean(it.name) .. "\t" .. Num(it.taken)
            .. (it.back > 0 and ("\t" .. string.format(GetString(SI_FURYSGUILDTOOLSET_N_PUT_BACK_PAREN), Num(it.back))) or "")
    end

    local parts = {}
    local first = table.concat(head, "\n")
    if #rows == 0 then return { first } end
    local cur, size = { first, "```", GetString(SI_FURYSGUILDTOOLSET_ITEM_COUNT) }, #first + 15
    for _, line in ipairs(rows) do
        if size + #line + 5 > DISCORD_MAX and #cur > 1 then
            cur[#cur + 1] = "```"
            parts[#parts + 1] = table.concat(cur, "\n")
            cur, size = { "```", GetString(SI_FURYSGUILDTOOLSET_ITEM_COUNT) }, 15
        end
        cur[#cur + 1] = line
        size = size + #line + 1
    end
    cur[#cur + 1] = "```"
    parts[#parts + 1] = table.concat(cur, "\n")
    return parts
end

I.WHAT, I.COVERS, I.T, I.Lower, I.Num, I.ZoneText, I.LocalStamp = WHAT, COVERS, T, Lower, Num, ZoneText, LocalStamp
I.UtcStamp, I.GuildsOf, I.LogModule, I.LogOn, I.BackText, I.Detail = UtcStamp, GuildsOf, LogModule, LogOn, BackText, Detail
I.Count, I.JoinText, I.LeftText = Count, JoinText, LeftText
