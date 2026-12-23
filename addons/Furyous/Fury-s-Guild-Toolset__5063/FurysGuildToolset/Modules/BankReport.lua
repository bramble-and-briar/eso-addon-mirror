-- Bank report (2026.12.07.01, Albert): everything one member did at one guild bank, for the
-- fallout after a guild bank robbery. Right-click a member in any tab > Bank report, or
-- /gt report @name. One window: when they joined (and who invited them), when they left or were
-- kicked, totals (items taken and put back, gold, deposits, the time span), every event or the
-- items added up, and two copies: Copy report (tabs, local time and UTC, plain numbers) for a ZOS
-- ticket, other guild leaders or a spreadsheet, and Copy for Discord (items added up, Discord
-- time codes, parts under Discord's 2,000 characters).
--
-- It reads the History log, or LibHistoire when the log is turned off. Nothing is built or
-- registered until the first report opens, and nothing runs while the window is closed. Your own
-- account name is never written into the copied text.

local GT = FurysGuildToolset
local U = GT.Util

local BR = {}
GT.BankReport = BR

local NAME = "FurysGuildToolset_BankReport"
local W, H = 1280, 770
local PAD = 22
local ROWS, ROW_H = 14, 26
local LIST_TOP = 300
local DISCORD_MAX = 1900      -- Discord allows 2,000 characters in one message; leave room

local ITEM_TYPES = { item_out = true, item_in = true }
local BANK_TYPES = { item_out = true, item_in = true, gold_out = true, gold_in = true }

local WHAT = {
    item_out = GetString(SI_FURYSGUILDTOOLSET_ITEM_TAKEN), item_in = GetString(SI_FURYSGUILDTOOLSET_ITEM_DEPOSITED), gold_out = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN), gold_in = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED),
    join = GetString(SI_FURYSGUILDTOOLSET_JOINED), app_ok = GetString(SI_FURYSGUILDTOOLSET_APPLICATION_ACCEPTED), invite = GetString(SI_FURYSGUILDTOOLSET_INVITED), leave = GetString(SI_FURYSGUILDTOOLSET_LEFT_2), kick = GetString(SI_FURYSGUILDTOOLSET_KICKED),
    promote = GetString(SI_FURYSGUILDTOOLSET_PROMOTED), demote = GetString(SI_FURYSGUILDTOOLSET_DEMOTED), bl_add = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED), bl_remove = GetString(SI_FURYSGUILDTOOLSET_OFF_THE_BLACKLIST),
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

local function Span(seconds)
    seconds = math.max(0, seconds or 0)
    local d = math.floor(seconds / 86400)
    local h = math.floor((seconds % 86400) / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if d > 0 then return string.format("%d d %d h", d, h) end
    if h > 0 then return string.format("%d h %d min", h, m) end
    return string.format("%d min", m)
end

------------------------------------------------------------------------------
-- Reading the member's events
------------------------------------------------------------------------------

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
        end
    end
    return byEntry
end

-- Works out everything the window and the copies show.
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
        r.coversText = string.format(GetString(SI_FURYSGUILDTOOLSET_SINCE_THEY_JOINED_TO), T().Date(from), T().Date(math.min(r.left and r.left.ts or now, now)))
    elseif covers == "all" then
        r.coversText = oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THERE_IS_FROM), T().Date(oldest)) or GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THERE_IS_2)
    elseif covers == "custom" then
        r.coversText = string.format(GetString(SI_FURYSGUILDTOOLSET_TO_3), T().DateTime(from), T().DateTime(to))
    else
        for _, c in ipairs(COVERS) do if c.id == covers then r.coversText = zo_strlower(c.label) end end
    end

    -- Rows in the period, with put back worked out over all their item events.
    local back = Returns(mine, guildId)
    local rows = {}
    local s = { stacks = 0, items = 0, wholeBack = 0, partBack = 0, itemsBack = 0, goldOut = 0, goldOutCount = 0,
                inStacks = 0, inItems = 0, goldIn = 0 }
    for _, e in ipairs(mine) do
        if e.ts >= from and e.ts < to then
            rows[#rows + 1] = e
            if e.t == "item_out" then
                local b = back[e]
                s.stacks, s.items = s.stacks + 1, s.items + (e.qty or 1)
                if b and b.returned > 0 then
                    s.itemsBack = s.itemsBack + b.returned
                    if b.returned >= b.taken then s.wholeBack = s.wholeBack + 1 else s.partBack = s.partBack + 1 end
                end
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
    if e.t == "invite" then return string.format(GetString(SI_FURYSGUILDTOOLSET_BY_WHO), e.who ~= "" and e.who or "?") end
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

------------------------------------------------------------------------------
-- Copy texts
------------------------------------------------------------------------------

local function JoinText(r, stamp)
    if not r.join then
        return r.oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_GOES_BACK_TO), stamp(r.oldest)) or GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_THERE_IS_2)
    end
    local when = stamp(r.join.ts)
    if r.join.t == "app_ok" and r.join.who ~= "" then return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_APPLICATION_ACCEPTED_BY), when, r.join.who)
    elseif r.invite and r.invite.who ~= "" then return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_INVITED_BY), when, r.invite.who) end
    return when
end

local function LeftText(r, stamp)
    if not r.left then return r.member and (GetString(SI_FURYSGUILDTOOLSET_STILL_A_MEMBER)) or GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_THERE_IS_2) end
    if r.left.t == "kick" then return string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_KICKED_BY), stamp(r.left.ts), (r.left.who ~= "") and r.left.who or "?") end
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
        "Covers\t" .. Clean(LocalStamp(r.from > 0 and r.from or (r.oldest or 0))) .. " to " .. Clean(LocalStamp(math.min(r.to, GetTimeStamp()))) .. " " .. zone,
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
        bits[#bits + 1] = string.format(GetString(r.left.t == "kick" and SI_FURYSGUILDTOOLSET_KICKED_WHEN or SI_FURYSGUILDTOOLSET_LEFT_WHEN), Code(r.left.ts, "f"))
    end
    if #bits > 0 then who = who .. " (" .. table.concat(bits, "; ") .. ")" end
    head[#head + 1] = who
    if s.stacks > 0 or s.goldOut > 0 then
        local took = {}
        if s.stacks > 0 then took[#took + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_ITEMS), s.stacks, Num(s.items)) end
        if s.goldOut > 0 then took[#took + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AMOUNT_GOLD), Num(s.goldOut)) end
        local when = ""
        if s.first and s.last then
            if s.last - s.first < 86400 then
                when = string.format(GetString(SI_FURYSGUILDTOOLSET_BETWEEN_AND_ON), Code(s.first, "t"), Code(s.last, "t"), Code(s.first, "D"))
            else
                when = string.format(GetString(SI_FURYSGUILDTOOLSET_BETWEEN_AND), Code(s.first, "f"), Code(s.last, "f"))
            end
        end
        local putBack = (s.wholeBack + s.partBack == 0) and (GetString(SI_FURYSGUILDTOOLSET_NOTHING))
            or string.format(GetString(SI_FURYSGUILDTOOLSET_OF_ITEMS), Num(s.itemsBack), Num(s.items))
        head[#head + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TOOK_PUT_BACK), table.concat(took, GetString(SI_LIST_AND_SEPARATOR)), when, putBack)
    else
        head[#head + 1] = GetString(SI_FURYSGUILDTOOLSET_TOOK_NOTHING_FROM_THE_BANK_IN)
    end
    if s.inStacks > 0 or s.goldIn > 0 then
        head[#head + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_DEPOSITED_STACKS_ITEMS_GOLD), s.inStacks, Num(s.inItems), Num(s.goldIn))
    end

    local rows = {}
    if s.goldOut > 0 then rows[#rows + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GOLD_TAB_AMOUNT), Num(s.goldOut)) end
    for _, it in ipairs(r.items) do
        rows[#rows + 1] = Clean(it.name) .. "\t" .. Num(it.taken) .. (it.back > 0 and ("\t" .. string.format(GetString(SI_FURYSGUILDTOOLSET_N_PUT_BACK_PAREN), Num(it.back))) or "")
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

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------

local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T().FONT_BODY)
    label:SetColor((color or T().TEXT):UnpackRGBA())
    return label
end

local COLS = {
    events = { { GetString(SI_FURYSGUILDTOOLSET_TIME), 190 }, { GetString(SI_FURYSGUILDTOOLSET_WHAT), 190 }, { GetString(SI_FURYSGUILDTOOLSET_ITEM_OR_DETAIL), 0 }, { GetString(SI_LIBFURY_W_COUNT), 130, true }, { GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), 200 } },
    items  = { { GetString(SI_LIBFURY_W_ITEM), 0 }, { GetString(SI_FURYSGUILDTOOLSET_STACKS_2), 110, true }, { GetString(SI_FURYSGUILDTOOLSET_TAKEN), 130, true }, { GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), 130, true }, { GetString(SI_FURYSGUILDTOOLSET_KEPT), 130, true } },
}

function BR:BuildWindow()
    local Th = T()
    local win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetDimensions(W, H)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 8)
    Th.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)   -- 2026.12.07.05 (Albert): Esc closes it, like the other windows
    self.win, self.title = win, title

    local x = Th.Button("$(parent)X", win, "X", function() self:Close() end, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_REPORT))
    x:SetDimensions(36, 28)
    x:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 10)

    local inner = W - 2 * PAD
    self.factsL = Label("$(parent)FactsL", win)
    self.factsL:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 62)
    self.factsL:SetWidth(inner / 2 - 10)
    self.factsR = Label("$(parent)FactsR", win)
    self.factsR:SetAnchor(TOPLEFT, win, TOPLEFT, PAD + inner / 2 + 10, 62)
    self.factsR:SetWidth(inner / 2 - 10)

    -- Four boxes: items taken, put back, gold taken, deposited.
    self.stats = {}
    local boxW = (inner - 3 * 12) / 4
    for i = 1, 4 do
        local left = PAD + (i - 1) * (boxW + 12)
        local edge = Th.Rect("$(parent)StatEdge" .. i, win, Th.EDGE, DL_BACKGROUND, 3)
        edge:SetAnchor(TOPLEFT, win, TOPLEFT, left, 150)
        edge:SetDimensions(boxW, 84)
        local fill = Th.Rect("$(parent)StatFill" .. i, win, Th.VOID, DL_BACKGROUND, 4)
        fill:SetAnchor(TOPLEFT, edge, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, edge, BOTTOMRIGHT, -1, -1)
        local a = Label("$(parent)StatA" .. i, win, Th.FONT_SMALL, Th.SUB)
        a:SetAnchor(TOPLEFT, edge, TOPLEFT, 12, 6)
        local b = Label("$(parent)StatB" .. i, win, Th.FONT_NUMBER, Th.TEXT)
        b:SetAnchor(TOPLEFT, a, BOTTOMLEFT, 0, 0)
        local c = Label("$(parent)StatC" .. i, win, Th.FONT_SMALL, Th.MUTED)
        c:SetAnchor(TOPLEFT, b, BOTTOMLEFT, 0, 0)
        self.stats[i] = { a = a, b = b, c = c }
    end

    self.span = Label("$(parent)Span", win, Th.FONT_BODY, Th.SUB)
    self.span:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 244)
    self.span:SetWidth(inner)

    -- Column headers and rows.
    self.heads = {}
    for i = 1, 5 do
        local h = Label("$(parent)Head" .. i, win, Th.FONT_HEADER, Th.BLUE)
        self.heads[i] = h
    end
    local line = Th.Rect("$(parent)HeadLine", win, Th.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_TOP - 2)
    line:SetDimensions(inner, 1)

    local list = WINDOW_MANAGER:CreateControl("$(parent)List", win, CT_CONTROL)
    list:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_TOP)
    list:SetDimensions(inner, ROWS * ROW_H)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(-delta * 3) end)
    self.list = list
    self.rows = {}
    for i = 1, ROWS do
        local row = WINDOW_MANAGER:CreateControl("$(parent)Row" .. i, list, CT_CONTROL)
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * ROW_H)
        row:SetDimensions(inner - 14, ROW_H)
        row:SetMouseEnabled(true)
        if i % 2 == 0 then
            local stripe = Th.Rect("$(parent)Stripe", row, Th.STRIPE, DL_BACKGROUND, 1)
            stripe:SetAnchorFill(row)
        end
        local hl = Th.Rect("$(parent)Highlight", row, Th.HOVER, DL_BACKGROUND, 2)
        hl:SetAnchorFill(row)
        hl:SetHidden(true)
        row.cells = {}
        for c = 1, 5 do
            local cell = Label("$(parent)Cell" .. c, row, Th.FONT_BODY, Th.TEXT)
            cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            cell:SetMaxLineCount(1)
            cell:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            row.cells[c] = cell
        end
        row:SetHandler("OnMouseEnter", function(control)
            Th.RowHover(control, true)
            if control.tip then GT.Report.ShowTip(control, control.tip) end
        end)
        row:SetHandler("OnMouseExit", function(control)
            Th.RowHover(control, false)
            GT.Report.HideTip()
        end)
        row:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(-delta * 3) end)
        self.rows[i] = row
    end
    local track = Th.Rect("$(parent)Track", list, Th.STRIPE, DL_BACKGROUND, 1)
    track:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    track:SetDimensions(6, ROWS * ROW_H)
    local thumb = Th.Rect("$(parent)Thumb", list, Th.EDGE, DL_CONTROLS, 2)
    thumb:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    thumb:SetWidth(6)
    self.track, self.thumb = track, thumb

    self.status = Label("$(parent)Status", win, Th.FONT_SMALL, Th.MUTED)
    self.status:SetAnchor(TOPLEFT, list, BOTTOMLEFT, 0, 8)
    self.status:SetWidth(inner)

    -- Footer buttons.
    local function Btn(key, text, onClick, tip, width)
        local b = Th.Button("$(parent)" .. key, win, text, onClick, tip)
        b:SetWidth(width or 170)
        self[key] = b
        return b
    end
    local covers = Btn("CoversBtn", GetString(SI_FURYSGUILDTOOLSET_COVERS), function(c) self:CoversMenu(c) end, GetString(SI_FURYSGUILDTOOLSET_WHAT_PERIOD_THE_REPORT_COVERS_IT), 210)
    covers:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -16)
    local view = Btn("ViewBtn", GetString(SI_FURYSGUILDTOOLSET_VIEW), function(c) self:ViewMenu(c) end, GetString(SI_FURYSGUILDTOOLSET_EVERY_EVENT_ONE_BY_ONE_OR), 170)
    view:SetAnchor(LEFT, covers, RIGHT, 10, 0)
    local guild = Btn("GuildBtn", GetString(SI_FURYSGUILDTOOLSET_GUILD_2), function(c) self:GuildMenu(c) end, GetString(SI_FURYSGUILDTOOLSET_THEY_HAVE_HISTORY_IN_MORE_THAN), 170)
    guild:SetAnchor(LEFT, view, RIGHT, 10, 0)
    local close = Btn("CloseBtn", GetString(SI_DIALOG_CLOSE), function() self:Close() end, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_REPORT), 100)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    local remove = Btn("RemoveBtn", GetString(SI_FURYSGUILDTOOLSET_KICK_OR_BLACKLIST), function(c) self:RemoveMenu(c) end,
        GetString(SI_FURYSGUILDTOOLSET_KICK_THEM_OR_ADD_THEM_TO), 190)
    remove:SetAnchor(RIGHT, close, LEFT, -10, 0)
    local discord = Btn("DiscordBtn", GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), function() self:CopyDiscord() end,
        GetString(SI_FURYSGUILDTOOLSET_A_SHORT_POST_FOR_DISCORD_THE), 180)
    discord:SetAnchor(RIGHT, remove, LEFT, -10, 0)
    local copy = Btn("CopyBtn", GetString(SI_FURYSGUILDTOOLSET_COPY_REPORT), function() self:CopyReport() end,
        GetString(SI_FURYSGUILDTOOLSET_THE_WHOLE_REPORT_AS_TEXT_FOR), 150)
    copy:SetAnchor(RIGHT, discord, LEFT, -10, 0)
end

function BR:Close()
    if self.win and not self.win:IsHidden() then SCENE_MANAGER:HideTopLevel(self.win) end
    GT.Report.HideTip()
end

function BR:Scroll(delta)
    local total = self.data and #self:ListRows() or 0
    self.offset = zo_clamp((self.offset or 0) + delta, 0, math.max(0, total - ROWS))
    self:DrawRows()
end

function BR:ListRows()
    if self.view == "items" then return self.data.items end
    return self.data.rows
end

local function Colored(color, text) return color:Colorize(text) end

function BR:DrawHeads()
    local cols = COLS[self.view] or COLS.events
    local inner = W - 2 * PAD - 14
    local fixed = 0
    for _, c in ipairs(cols) do fixed = fixed + c[2] end
    local x = 0
    self.colX = {}
    for i, c in ipairs(cols) do
        local width = c[2] > 0 and c[2] or (inner - fixed)
        self.colX[i] = { x = x, w = width, right = c[3] }
        local h = self.heads[i]
        h:ClearAnchors()
        h:SetAnchor(BOTTOMLEFT, self.win, TOPLEFT, PAD + x + (c[3] and 0 or 6), LIST_TOP - 4)
        h:SetDimensions(width - 12, 24)
        h:SetHorizontalAlignment(c[3] and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        local text = c[1]
        if i == 1 and self.view ~= "items" then text = string.format(GetString(SI_FURYSGUILDTOOLSET_TIME_ZONE_HEAD), ZoneText(GetTimeStamp())) end
        h:SetText(text)
        h:SetHidden(false)
        x = x + width
    end
    for i = #cols + 1, 5 do self.heads[i]:SetHidden(true) end
    for _, row in ipairs(self.rows) do
        for i, cell in ipairs(row.cells) do
            local col = self.colX[i]
            cell:ClearAnchors()
            if col then
                cell:SetAnchor(TOPLEFT, row, TOPLEFT, col.x + (col.right and 0 or 6), 0)
                cell:SetDimensions(col.w - 12, ROW_H)
                cell:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
                cell:SetHidden(false)
            else
                cell:SetHidden(true)
            end
        end
    end
end

function BR:DrawRows()
    local Th = T()
    local r = self.data
    local list = self:ListRows()
    local total = #list
    self.offset = zo_clamp(self.offset or 0, 0, math.max(0, total - ROWS))
    for i, row in ipairs(self.rows) do
        local item = list[self.offset + i]
        row:SetHidden(item == nil)
        row.tip = nil
        if item then
            local c = row.cells
            if self.view == "items" then
                c[1]:SetText(item.name)
                c[2]:SetText(Num(item.stacks))
                c[3]:SetText(Num(item.taken))
                c[4]:SetText(Num(item.back))
                c[5]:SetText(Num(item.taken - item.back))
                for k = 1, 5 do c[k]:SetColor(Th.TEXT:UnpackRGBA()) end
                c[1]:SetColor(Th.ORANGE:UnpackRGBA())
                row.tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKEN_IN_STACKS_PUT_BACK_KEPT), item.name, Num(item.taken), item.stacks,
                    Num(item.back), Num(item.taken - item.back))
            else
                local e = item
                local what = WHAT[e.t] or e.t
                local count = Count(e)
                c[1]:SetText(Th.DateTime(e.ts))
                c[2]:SetText(what)
                c[3]:SetText(Detail(e))
                c[4]:SetText(count and ((e.t == "gold_out" or e.t == "gold_in") and (Num(count) .. "g") or Num(count)) or "")
                c[5]:SetText(e.t == "item_out" and (BackText(r, e)) or "")
                local color = Th.SUB
                if e.t == "item_out" or e.t == "gold_out" then color = Th.ORANGE
                elseif e.t == "item_in" or e.t == "gold_in" then color = Th.GOOD end
                c[1]:SetColor(Th.SUB:UnpackRGBA())
                c[2]:SetColor(color:UnpackRGBA())
                c[3]:SetColor(Th.TEXT:UnpackRGBA())
                c[4]:SetColor(Th.TEXT:UnpackRGBA())
                c[5]:SetColor(Th.SUB:UnpackRGBA())
                row.tip = string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_TIME_UTC), what, Detail(e),
                    count and string.format(GetString(SI_FURYSGUILDTOOLSET_COUNT_N), Num(count)) or "", LocalStamp(e.ts), UtcStamp(e.ts))
            end
        end
    end
    -- Scroll bar: the thumb's size and place show where the list is.
    if total > ROWS then
        local height = ROWS * ROW_H
        local size = math.max(24, math.floor(height * ROWS / total))
        local top = math.floor((height - size) * self.offset / (total - ROWS))
        self.thumb:ClearAnchors()
        self.thumb:SetAnchor(TOPRIGHT, self.list, TOPRIGHT, 0, top)
        self.thumb:SetHeight(size)
        self.thumb:SetHidden(false)
        self.track:SetHidden(false)
    else
        self.thumb:SetHidden(true)
        self.track:SetHidden(true)
    end
    local shown = total == 0 and (GetString(SI_FURYSGUILDTOOLSET_NOTHING_IN_THIS_PERIOD))
        or string.format(GetString(SI_FURYSGUILDTOOLSET_ROWS_TO_OF_SCROLL_THE_LIST),
            self.offset + 1, math.min(total, self.offset + ROWS), total)
    local source = LogOn() and (GetString(SI_FURYSGUILDTOOLSET_FROM_THE_HISTORY_LOG)) or GetString(SI_FURYSGUILDTOOLSET_FROM_LIBHISTOIRE_THE_HISTORY_LOG_IS)
    if self.loading then source = GetString(SI_FURYSGUILDTOOLSET_READING_LIBHISTOIRE) end
    if self.notes and #self.notes > 0 then source = source .. " " .. table.concat(self.notes, " ") end
    self.status:SetText(shown .. "  " .. source)
end

function BR:Draw()
    if not self.win then return end
    local Th = T()
    local r = self:Build()
    self.data = r
    Th.SetTitle(self.win, string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_NAME_IN_GUILD), r.name, r.guild), GT.version)

    local label = function(text) return Colored(Th.BLUE, text .. ":") .. " " end
    local zone = ZoneText(GetTimeStamp())
    local function Stamp(ts) return Th.DateTime(ts) end
    local inGuild = ""
    if r.join then
        local til = r.left and r.left.ts or GetTimeStamp()
        inGuild = string.format(GetString(SI_FURYSGUILDTOOLSET_IN_THE_GUILD), Span(til - r.join.ts))
    end
    self.factsL:SetText(table.concat({
        label(GetString(SI_FURYSGUILDTOOLSET_MEMBER)) .. r.name .. (r.rank and string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_PAREN), r.rank) or ""),
        label(GetString(SI_FURYSGUILDTOOLSET_JOINED)) .. JoinText(r, Stamp),
        label(GetString(SI_FURYSGUILDTOOLSET_COVERS)) .. (r.coversText or ""),
    }, "\n"))
    self.factsR:SetText(table.concat({
        label(GetString(SI_FURYSGUILDTOOLSET_GUILD_2)) .. r.guild,
        label(GetString(SI_FURYSGUILDTOOLSET_LEFT_2)) .. LeftText(r, Stamp) .. inGuild,
        label(GetString(SI_FURYSGUILDTOOLSET_TIMES)) .. string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_TIME_ZONE_COPY_REPORT_ADDS_UTC), zone),
    }, "\n"))

    local s = r.sums
    local boxes = {
        { GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN), string.format(GetString(s.stacks == 1 and SI_FURYSGUILDTOOLSET_N_STACK_ONE or SI_FURYSGUILDTOOLSET_N_STACKS_MANY), s.stacks), string.format(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS_NUM), Num(s.items)) },
        { GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), (s.wholeBack + s.partBack == 0) and (GetString(SI_FURYSGUILDTOOLSET_NOTHING_2)) or string.format(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS_NUM), Num(s.itemsBack)),
            string.format(GetString((s.wholeBack + s.partBack == 1) and SI_FURYSGUILDTOOLSET_N_STACK_ONE_WHOLE_PARTLY or SI_FURYSGUILDTOOLSET_N_STACKS_WHOLE_PARTLY), s.wholeBack + s.partBack, s.wholeBack, s.partBack) },
        { GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN), U.FormatGold(s.goldOut), string.format(GetString(s.goldOutCount == 1 and SI_FURYSGUILDTOOLSET_N_WITHDRAWAL_ONE or SI_FURYSGUILDTOOLSET_N_WITHDRAWALS_MANY), s.goldOutCount) },
        { GetString(SI_FURYSGUILDTOOLSET_DEPOSITED), string.format(GetString(s.inStacks == 1 and SI_FURYSGUILDTOOLSET_N_STACK_ONE or SI_FURYSGUILDTOOLSET_N_STACKS_MANY), s.inStacks), string.format(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS_NUM_GOLD), Num(s.inItems), U.FormatGold(s.goldIn)) },
    }
    for i, box in ipairs(boxes) do
        self.stats[i].a:SetText(box[1])
        self.stats[i].b:SetText(box[2])
        self.stats[i].c:SetText(box[3])
    end

    if s.first then
        local text = string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_TAKEN_BETWEEN_AND), Th.DateTime(s.first), Th.DateTime(s.last), Span(s.last - s.first))
        if r.left and r.left.ts >= s.last then
            text = text .. string.format(GetString(r.left.t == "kick" and SI_FURYSGUILDTOOLSET_KICKED_LATER or SI_FURYSGUILDTOOLSET_LEFT_THE_GUILD_LATER), Span(r.left.ts - s.last))
        end
        self.span:SetText(text)
    else
        self.span:SetText(GetString(SI_FURYSGUILDTOOLSET_THEY_TOOK_NOTHING_FROM_THE_BANK))
    end

    local coversLabel = GetString(SI_FURYSGUILDTOOLSET_COVERS_SINCE_THEY_JOINED)
    for _, c in ipairs(COVERS) do
        if c.id == r.covers then coversLabel = string.format(GetString(SI_FURYSGUILDTOOLSET_COVERS_WHAT), (zo_strlower(c.label):gsub("%.%.%.$", ""))) end
    end
    if r.covers == "custom" then coversLabel = GetString(SI_FURYSGUILDTOOLSET_COVERS_YOUR_DATES) end
    self.CoversBtn:SetText(coversLabel .. "")
    self.ViewBtn:SetText(self.view == "items" and (GetString(SI_FURYSGUILDTOOLSET_VIEW_BY_ITEM)) or GetString(SI_FURYSGUILDTOOLSET_VIEW_EVERY_EVENT))
    self.GuildBtn:SetHidden(#(self.guilds or {}) < 2)
    self.GuildBtn:SetText(r.guild .. "")
    local removable = #GT.Report.RemoveItems(r.name, { guildId = r.guildId }) > 0
    self.RemoveBtn:SetEnabled(removable)
    self.RemoveBtn:SetText(r.member and (GetString(SI_FURYSGUILDTOOLSET_KICK_OR_BLACKLIST)) or GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_2))

    self:DrawHeads()
    self:DrawRows()
end

------------------------------------------------------------------------------
-- Menus
------------------------------------------------------------------------------

local function Menu(control, entries)
    ClearMenu()
    for _, entry in ipairs(entries) do
        AddCustomMenuItem(entry.label, entry.fn)
    end
    ShowMenu(control)
end

function BR:CoversMenu(control)
    local entries = {}
    for _, c in ipairs(COVERS) do
        local id = c.id
        entries[#entries + 1] = { label = GT.Report.Pick(c.label, self.covers == id or (id == "joined" and self.data and self.data.covers == "all" and self.covers == "joined")),
            fn = function()
                if id == "custom" then self:PickDates() return end
                self.covers, self.offset = id, 0
                self:Draw()
            end }
    end
    Menu(control, entries)
end

function BR:PickDates()
    local now = GetTimeStamp()
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_FROM),
        what = GetString(SI_FURYSGUILDTOOLSET_FROM),
        value = self.from or (now - 7 * 86400),
        check = function(ts) if ts > now then return GetString(SI_FURYSGUILDTOOLSET_THAT_S_IN_THE_FUTURE_PICK) end end,
        okText = GetString(SI_FURYSGUILDTOOLSET_NEXT),
        okTip = GetString(SI_FURYSGUILDTOOLSET_THE_REPORT_STARTS_HERE_NEXT_YOU),
        onPick = function(from)
            GT.DatePicker:Open({
                title = GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_UNTIL),
                what = GetString(SI_FURYSGUILDTOOLSET_UNTIL),
                value = math.max(self.to or now, from + 3600),
                min = from,
                check = function(ts) if ts <= from then return GetString(SI_FURYSGUILDTOOLSET_THAT_S_BEFORE_THE_START_YOU) end end,
                okText = GetString(SI_FURYSGUILDTOOLSET_SHOW_2),
                okTip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_THEY_DID_BETWEEN_THE),
                onPick = function(to)
                    self.from, self.to, self.covers, self.offset = from, to, "custom", 0
                    self:Draw()
                    GT.Theme.OnTop(self.win)
                end,
            })
        end,
    })
end

function BR:ViewMenu(control)
    Menu(control, {
        { label = GT.Report.Pick(GetString(SI_FURYSGUILDTOOLSET_EVERY_EVENT), self.view ~= "items"), fn = function() self.view, self.offset = "events", 0; self:Draw() end },
        { label = GT.Report.Pick(GetString(SI_FURYSGUILDTOOLSET_BY_ITEM_WHAT_THEY_TOOK_ADDED), self.view == "items"), fn = function() self.view, self.offset = "items", 0; self:Draw() end },
    })
end

function BR:GuildMenu(control)
    local entries = {}
    for _, g in ipairs(self.guilds or {}) do
        local id = g
        entries[#entries + 1] = { label = GT.Report.Pick(U.GuildName(id), self.guildId == id), fn = function() self:Open(self.name, id) end }
    end
    Menu(control, entries)
end

function BR:RemoveMenu(control)
    local items = GT.Report.RemoveItems(self.name, { guildId = self.guildId, onDone = function() if self.win and not self.win:IsHidden() then self:Draw() end end })
    if #items == 0 then return end
    local entries = {}
    for _, item in ipairs(items) do entries[#entries + 1] = { label = item.label, fn = function() item.fn(control) end } end
    Menu(control, entries)
end

------------------------------------------------------------------------------
-- Copies
------------------------------------------------------------------------------

local function StealthStop()
    if LibFury:HidesGold() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_STEALTH_MODE_HIDES_GOLD_AMOUNTS_SO))
        return true
    end
    return false
end

function BR:CopyReport()
    if not self.data or StealthStop() then return end
    GT.Report:ShowTextParts({ table.concat(self:ReportLines(self.data), "\n") }, string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_REPORT_NAME), self.data.name),
        GetString(SI_FURYSGUILDTOOLSET_FOR_A_ZOS_TICKET_ANOTHER_GUILD))
end

function BR:CopyDiscord()
    if not self.data or StealthStop() then return end
    GT.Report:ShowTextParts(self:DiscordParts(self.data), string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_FOR_DISCORD_NAME), self.data.name),
        GetString(SI_FURYSGUILDTOOLSET_ONE_PART_IS_ONE_DISCORD_MESSAGE))
end

------------------------------------------------------------------------------
-- Opening
------------------------------------------------------------------------------

-- Opens the report for displayName in guildId (nil or 0: the guild they last used the bank in).
function BR:Open(displayName, guildId)
    displayName = zo_strtrim(displayName or "")
    if displayName == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_TYPE_AN_NAME_FOR))
        return
    end
    if displayName:sub(1, 1) ~= "@" then displayName = "@" .. displayName end
    local key = Lower(displayName)

    -- Which guilds they have history in (the History log), plus the one asked for.
    local guilds = LogOn() and GuildsOf(LogModule().entries or {}, key) or {}
    if guildId and guildId ~= 0 then
        local found = false
        for _, g in ipairs(guilds) do if g == guildId then found = true end end
        if not found then table.insert(guilds, 1, guildId) end
    end
    if #guilds == 0 then
        for _, g in ipairs(U.GetGuildIds()) do
            if U.IsMember(g, displayName) and GT:IsAlertGuild(g) then guilds[#guilds + 1] = g end
        end
    end
    if #guilds == 0 then
        for _, g in ipairs(U.GetGuildIds()) do
            if GT:IsAlertGuild(g) then guilds[#guilds + 1] = g end
        end
    end
    if #guilds == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_NO_GUILD_IS_TICKED))
        return
    end
    if not guildId or guildId == 0 then guildId = guilds[1] end

    if self.name ~= displayName then self.covers, self.view, self.from, self.to = "joined", "events", nil, nil end
    self.name, self.guildId, self.guilds, self.offset = displayName, guildId, guilds, 0
    self.covers = self.covers or "joined"
    self.view = self.view or "events"
    if not self.win then self:BuildWindow() end
    self.notes, self.loading = nil, false

    if not LogOn() then
        if not GT:IsAlertGuild(guildId) then
            self.notes = { GetString(SI_FURYSGUILDTOOLSET_THIS_GUILD_ISN_T_TICKED_UNDER) }
        else
            self.loading = true
            local asked = guildId
            self:ReadLibHistoire(guildId, function()
                if self.guildId ~= asked then return end
                self.loading = false
                local cache = self.lhCache[tostring(asked)]
                self.notes = (cache and #cache.notes > 0) and cache.notes or nil
                if self.win and not self.win:IsHidden() then self:Draw() end
            end)
        end
    end
    self:Draw()
    U.ShowOnTop(self.win)
end

-- The "Bank report" line for a right-click menu.
function BR.MenuItem(displayName, guildId)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_FOR_NAME), displayName),
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THEY_TOOK_FROM_AND_PUT),
        fn = function() BR:Open(displayName, guildId) end }
end
